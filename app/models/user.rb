class User < ApplicationRecord
  ROLES = %w[admin manager technician requester].freeze

  # Auth lokal (Devise/JWT-lokal/password/2FA-LDAP) DIMATIKAN TOTAL.
  # Satu-satunya jalan masuk = SSO pusat Nathara via Sso::Provisioner
  # (anchor supabase_sub, fallback email). Kolom kredensial lama tetap ada di
  # DB tahap-1 (nullable, diabaikan) dan di-drop tahap-2 (backup + approval).

  INVITATION_TTL = 7.days

  include Auditable

  # A whitelist: sign-in counters, tokens and preferences change all the time and are not edits.
  audited watch: %w[first_name last_name email role phone job_title department hourly_rate],
          values: %w[role]
  include EmailPreferences

  belongs_to :organization

  normalizes :email, with: ->(address) { address.to_s.strip.downcase }
  normalizes :locale, with: ->(code) { code.to_s.strip.presence }
  validate :locale_is_offered
  belongs_to :invited_by, class_name: "User", optional: true
  has_many :site_memberships, dependent: :delete_all
  has_many :sites, through: :site_memberships
  has_many :assigned_work_orders,  class_name: "WorkOrder", foreign_key: :assignee_id,   dependent: :nullify
  has_many :requested_work_orders, class_name: "WorkOrder", foreign_key: :requester_id, dependent: :nullify
  has_many :verified_work_orders,  class_name: "WorkOrder", foreign_key: :verified_by_id, dependent: :nullify
  has_many :comments, dependent: :destroy
  has_many :push_subscriptions, dependent: :destroy
  has_many :saved_reports, dependent: :destroy

  # Deactivation ends every live-update connection for this person.
  after_commit(on: :update, if: -> { saved_change_to_deactivated_at? }) { LiveConnections.close_for(self) }

  validates :email, presence: true, uniqueness: { case_sensitive: false },
            format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :role, inclusion: { in: ROLES }
  validates :first_name, :last_name, presence: true
  validates :hourly_rate, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100_000 }, allow_nil: true

  scope :by_role, ->(role) { where(role: role) }
  scope :active, -> { where(deactivated_at: nil) }
  scope :technicians, -> { where(role: "technician") }
  scope :managers, -> { where(role: %w[admin manager]) }

  # What the audit log calls this person.
  def audit_name = full_name.presence || email

  def full_name
    "#{first_name} #{last_name}".strip
  end

  # The profile form edits one name field. The first word is the first name and the
  # rest is the last name; a single word leaves the last name blank, which fails validation.
  def full_name=(value)
    first, last = value.to_s.strip.split(/\s+/, 2)
    self.first_name = first
    self.last_name = last
  end

  # Deactivated people cannot sign in, and every session they hold stops working
  # (guard SSO menolak + cookie sesi dihapus saat re-check).
  def active?
    deactivated_at.nil?
  end

  # admin?, manager?, technician? and requester? check the user's own role only.
  # The policies layer the hierarchy on top (see ApplicationPolicy).
  ROLES.each do |name|
    define_method(:"#{name}?") { role == name }
  end

  # ── Invitations ──────────────────────────────────────────────────────────
  # Only a digest of the token is stored, so a raw link is shown once. Sending a
  # new invitation replaces the old link. ADAPT SSO: undangan TANPA password —
  # penerima login via SSO pusat (linking otomatis via email).
  def self.find_by_invitation_token(raw_token)
    return nil if raw_token.blank?
    find_by(invitation_token_digest: invitation_digest(raw_token))
  end

  def self.invitation_digest(raw_token)
    Digest::SHA256.hexdigest(raw_token.to_s)
  end

  # Returns the raw token to put in the invitation link.
  def invite!(invited_by:)
    raw_token = SecureRandom.urlsafe_base64(32)
    update!(
      invitation_token_digest: self.class.invitation_digest(raw_token),
      invitation_sent_at:      Time.current,
      invitation_accepted_at:  nil,
      invited_by:              invited_by
    )
    raw_token
  end

  def invitation_pending?
    invitation_token_digest.present? && invitation_accepted_at.nil?
  end

  def invitation_expired?
    invitation_sent_at.blank? || invitation_sent_at < INVITATION_TTL.ago
  end

  # Menerima undangan = menandai diterima (TANPA password). Akses diberikan
  # saat login via SSO pusat (Sso::Provisioner menautkan supabase_sub/email).
  def accept_invitation_sso!
    update!(
      invitation_token_digest: nil,
      invitation_accepted_at:  Time.current
    )
  end

  def manager_or_above?
    role.in?(%w[admin manager])
  end

  private

  # Deactivating and reactivating a person are events of their own in the log.
  def audit_update_verb
    return unless saved_change_to_deactivated_at?

    deactivated_at.present? ? "deactivated" : "reactivated"
  end

  def locale_is_offered
    errors.add(:locale, "is not one of the available languages") if locale.present? && !Locales.available?(locale)
  end
end
