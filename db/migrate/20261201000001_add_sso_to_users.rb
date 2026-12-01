# Aditif SSO pusat Nathara (tahap-1): anchor akun ke identitas SSO.
# - users.supabase_sub: identitas SSO (NULL untuk user lama yg belum di-link).
# - index partial-unique: aman untuk NULL (user lama), unik untuk terisi.
# - users.sso_role_raw: klaim peran mentah (audit/forensik mapping).
# Rollback: bin/rails db:rollback STEP=1 (aditif, aman).
# Tahap-2 (setelah SSO hijau + pg_dump + approval): drop kolom kredensial lokal.
class AddSsoToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :supabase_sub, :string
    add_index :users, :supabase_sub, unique: true, where: "supabase_sub IS NOT NULL", name: "index_users_on_supabase_sub"
    add_column :users, :sso_role_raw, :string
  end
end
