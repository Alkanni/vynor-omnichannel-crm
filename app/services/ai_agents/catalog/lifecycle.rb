# Archives and restores a product of an AI agent (#238), which nothing deletes (see AiAgent::Product).
#
# Archiving a variable product sets only its own archived_at, so its variants keep theirs: restoring it brings back exactly
# the variants that were active before, and one archived on its own stays archived. A variant is archived or restored on
# its own only while its variable product is active, the last active variant of one cannot be archived, and a restored
# variant cannot take the name of an active sibling. Each change holds a lock on the variable product (or on the product
# itself), which adding a variant also takes, so that two changes at once see each other; it goes in the product's history
# with the operation as its comment. A refused change raises CustomExceptions::AiAgent::ProductLifecycle.
class AiAgents::Catalog::Lifecycle
  pattr_initialize :product

  def archive!
    locked do
      refuse(:already_archived) if product.archived_at?
      if product.variant?
        refuse(:parent_archived) if product.parent.archived_at?
        refuse(:last_active_variant) unless product.parent.variants.where(archived_at: nil).where.not(id: product.id).exists?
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

  private

  # The product is loaded again once the lock is held, since another change may have come first.
  def locked
    holder = product.parent || product
    holder.with_lock do
      product.reload unless holder == product
      yield
    end
  end

  def refuse(reason)
    raise CustomExceptions::AiAgent::ProductLifecycle, reason
  end
end
