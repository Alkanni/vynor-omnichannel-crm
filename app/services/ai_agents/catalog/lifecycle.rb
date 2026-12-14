# Archives and restores a product of an AI agent (#238), which nothing deletes (see AiAgent::Product), converts a simple
# product to a variable one, and moves a variant to another variable product (#239).
#
# Archiving a variable product sets only its own archived_at, so its variants keep theirs: restoring it brings back exactly
# the variants that were active before, and one archived on its own stays archived. A variant is archived, restored, or
# moved only while its variable product is active, the last active variant of one can be neither archived nor moved away,
# and a restored or moved variant cannot take the name of an active sibling. Each change holds a lock on the variable
# product (or on the product itself), which adding a variant also takes, so that two changes at once see each other; a move
# holds those of both variable products, taken in id order, so that of two moves between the same two the later one waits
# for the earlier one instead of each holding the lock the other waits for.
# A change goes in the product's history with the operation as its comment. A refused change raises
# CustomExceptions::AiAgent::ProductLifecycle, or ActiveRecord::RecordInvalid for what the product itself does not allow.
class AiAgents::Catalog::Lifecycle
  pattr_initialize :product

  def archive!
    locked do
      refuse(:already_archived) if product.archived_at?
      if product.variant?
        refuse(:parent_archived) if product.parent.archived_at?
        refuse(:last_active_variant) unless other_active_variants?
      end
      product.update!(archived_at: Time.current, audit_comment: 'archive')
    end
  end

  def restore!
    locked do
      refuse(:not_archived) unless product.archived_at?
      refuse(:parent_archived) if product.variant? && product.parent.archived_at?
      product.update!(archived_at: nil, audit_comment: 'restore')
    end
  end

  # Makes the simple product a variable one, which keeps its id, SKU, name, description, brand, category, image, promotions,
  # and history, and gives its sale fields to its first variant, of variant (variant_name, and an sku generated when blank).
  # The first variant has no image of its own, so the product's is shown.
  def convert!(variant)
    locked do
      refuse(:not_simple) unless product.simple?
      sale = product.slice(*AiAgent::Product::SALE_FIELDS)
      product.update!(AiAgent::Product::SALE_FIELDS.index_with(nil).merge(product_type: 'variable', audit_comment: 'convert'))
      product.build_variant(variant.to_h.merge(sale)).save!
    end
  end

  # Moves the variant to the target variable product, keeping its SKU, sale fields, and image; it shares the name,
  # description, brand, and category of the target from then on. The product checks that the target is an active variable
  # product of the same agent and that no active variant of it has the same name.
  def move!(target)
    locked(target) do
      refuse(:not_variant) unless product.variant?
      refuse(:parent_archived) if product.parent.archived_at?
      refuse(:same_parent) if product.parent == target
      refuse(:last_active_variant) unless other_active_variants?
      product.update!(parent: target, audit_comment: 'move')
    end
  end

  private

  # The products are loaded again once the locks are held, since another change may have come first (a simple or variable
  # product holds its own lock, which loads it). A variant moved to another variable product meanwhile is refused, since the
  # lock held is not that of its variable product any more.
  def locked(*others)
    holders = [product.parent || product, *others].uniq.sort_by(&:id)
    AiAgent::Product.transaction do
      holders.each(&:lock!)
      product.reload if product.variant?
      refuse(:changed) if product.variant? && holders.exclude?(product.parent)
      yield
    end
  end

  def other_active_variants?
    product.parent.variants.where(archived_at: nil).where.not(id: product.id).exists?
  end

  def refuse(reason)
    raise CustomExceptions::AiAgent::ProductLifecycle, reason
  end
end
