require "../spec_helper"

describe Authority::Role do
  it "is spelled in snake case" do
    Authority::Role::SuperAdmin.name.should eq "super_admin"
    Authority::Role.from_name?("super_admin").should eq Authority::Role::SuperAdmin
    Authority::Role.from_name?("root").should be_nil
  end

  it "manages roles up to its own, from admin on" do
    admin = Authority::Role::Admin
    admin.manages?(:user).should be_true
    admin.manages?(:admin).should be_true
    admin.manages?(:super_admin).should be_false
    Authority::Role::Viewer.manages?(:user).should be_false
  end
end
