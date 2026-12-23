require 'rails_helper'

RSpec.describe AiAgents::Catalog::ExportSelection do
  subject(:selection) { described_class.new(ai_agent) }

  let(:ai_agent) { create(:ai_agent) }
  let!(:simple) { create(:ai_agent_product, ai_agent: ai_agent, sku: 'SMP-1') }
  let!(:oil) do
    build(:ai_agent_variable_product, ai_agent: ai_agent, sku: 'OIL', variant_names: %w[1L 4L 5L]).tap do |product|
      product.variants.each_with_index { |variant, index| variant.sku = "OIL-#{index + 1}" }
      product.save!
    end
  end
  let!(:tire) { create(:ai_agent_variable_product, ai_agent: ai_agent, sku: 'TIRE', variant_names: %w[R14 R15]) }
  let!(:archived) { create(:ai_agent_product, ai_agent: ai_agent, sku: 'OLD-1') }

  before do
    AiAgents::Catalog::Lifecycle.new(oil.variants.third).archive!
    AiAgents::Catalog::Lifecycle.new(archived).archive!
  end

  # The SKUs of each family, the head first.
  def skus(families)
    families.map { |head, variants| [head.sku, *variants.map(&:sku)] }
  end

  it 'exports every active simple and variable product, each variable one with its active variants, newest first (AC1)' do
    expect(skus(selection.families(selection.active_heads))).to eq([%w[TIRE] + tire.variants.map(&:sku), %w[OIL OIL-1 OIL-2], %w[SMP-1]])
  end

  it 'exports a chosen variant with its variable product once and without the other variants (AC1)' do
    expect(skus(selection.chosen([oil.variants.first.id]))).to eq([%w[OIL OIL-1]])
    expect(skus(selection.chosen(oil.variants.first(2).map(&:id)))).to eq([%w[OIL OIL-1 OIL-2]])
  end

  # An update writes a new row version, which a sequential scan returns after the untouched rows, so without ORDER BY
  # the updated variant came last whenever the planner picked such a scan (#373). Index scans are turned off for this
  # example's transaction to get that plan every time.
  it 'keeps chosen variants in id order after the first one was updated' do
    oil.variants.first.update!(stock: 7)
    %w[enable_indexscan enable_bitmapscan enable_indexonlyscan].each do |setting|
      ActiveRecord::Base.connection.execute("SET LOCAL #{setting} = off")
    end

    expect(skus(selection.chosen(oil.variants.first(2).map(&:id)))).to eq([%w[OIL OIL-1 OIL-2]])
  end

  it 'exports a chosen variable product with all its active variants, also when one of its variants is chosen too (AC1)' do
    expect(skus(selection.chosen([oil.id]))).to eq([%w[OIL OIL-1 OIL-2]])
    expect(skus(selection.chosen([oil.variants.first.id, oil.id, oil.id]))).to eq([%w[OIL OIL-1 OIL-2]])
    expect(skus(selection.chosen([simple.id, oil.variants.second.id, tire.id]))).to eq(
      [%w[TIRE] + tire.variants.map(&:sku), %w[OIL OIL-2], %w[SMP-1]]
    )
  end

  it 'never exports an archived product, a variant of an archived one, or a product of another agent (AC1, AC4)' do
    other = create(:ai_agent_product, ai_agent: create(:ai_agent, account: ai_agent.account))
    AiAgents::Catalog::Lifecycle.new(tire).archive!

    expect(selection.chosen([archived.id, oil.variants.third.id, tire.id, tire.variants.first.id, other.id])).to be_empty
    expect(skus(selection.families(selection.active_heads))).to eq([%w[OIL OIL-1 OIL-2], %w[SMP-1]])
  end
end
