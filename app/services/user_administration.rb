# What an admin may do to the people in their company: deactivate, reactivate, change
# role, delete. Refuses anything that could lock the company out of its own system.
class UserAdministration
  class Refused < StandardError; end

  class << self
    def deactivate!(user, by:)
      guard_self!(user, by, "deactivate your own account")
      guarded(user) do
        user.update!(deactivated_at: Time.current)
      end
    end

    def reactivate!(user)
      user.update!(deactivated_at: nil)
    end

    def change_role!(user, role, by:)
      raise Refused, "#{role.inspect} is not a role" unless User::ROLES.include?(role.to_s)
      return user if user.role == role.to_s

      guard_self!(user, by, "change your own role")
      guarded(user) { user.update!(role: role.to_s) }
    end

    # Admin mengelola mapping peran, bukan kredensial (password/2FA lokal DIMATIKAN;
    # kredensial dipegang SSO pusat Nathara).
    def delete!(user, by:)
      guard_self!(user, by, "delete your own account")
      guarded(user) { user.destroy! }
    rescue ActiveRecord::InvalidForeignKey
      # Anyone who has signed in is in the audit log, which keeps who did what: deactivating ends their access instead.
      raise Refused, "#{user.full_name} appears in the audit log, so they cannot be deleted. Deactivate them instead."
    end

    private

    def guard_self!(user, by, action)
      raise Refused, "You can't #{action}." if user.id == by.id
    end

    # Serialize on the company row so two admins cannot remove each other at once, and
    # never let the last active admin go.
    def guarded(user)
      user.organization.with_lock do
        yield
        raise Refused, "At least one active admin is required." if user.organization.users.active.where(role: "admin").none?
      end
    end
  end
end
