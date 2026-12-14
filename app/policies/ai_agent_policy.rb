class AiAgentPolicy < ApplicationPolicy
  def index?
    @account_user.administrator?
  end

  def show?
    @account_user.administrator?
  end

  def models?
    @account_user.administrator?
  end

  def create?
    @account_user.administrator?
  end

  def update?
    @account_user.administrator?
  end

  def destroy?
    @account_user.administrator?
  end

  def duplicate?
    @account_user.administrator?
  end

  def train?
    @account_user.administrator?
  end

  def playground?
    @account_user.administrator?
  end

  def retrieval_test?
    @account_user.administrator?
  end

  # Adding, renaming, and deleting the brands, categories, and price units of the products.
  def product_options_manage?
    @account_user.administrator?
  end

  # Archiving products, restoring them, and reading their history (#238).
  def products_archive?
    @account_user.administrator?
  end

  def products_restore?
    @account_user.administrator?
  end

  def product_history?
    @account_user.administrator?
  end

  # Converting a simple product to a variable one and moving a variant to another variable product (#239).
  def products_convert?
    @account_user.administrator?
  end

  def products_move?
    @account_user.administrator?
  end

  # Importing products from a spreadsheet and reading the import history (#240).
  def products_import?
    @account_user.administrator?
  end

  # Exporting products to a spreadsheet (#241).
  def products_export?
    @account_user.administrator?
  end
end
