FactoryBot.define do
  factory :user do
    organization
    email                 { Faker::Internet.unique.email }
    first_name            { Faker::Name.first_name }
    last_name             { Faker::Name.last_name }
    role                  { "technician" }

    trait :admin do
      role { "admin" }
    end

    trait :manager do
      role { "manager" }
    end

    trait :requester do
      role { "requester" }
    end
  end
end
