require "test_helper"

class UserTest < ActiveSupport::TestCase
  def setup
    @user = users(:employee)
  end

  # Validações
  test "should be valid with valid attributes" do
    user = User.new(
      email: "test@example.com",
      password: "password123",
      password_confirmation: "password123",
      name: "Test User",
      user_type: :employee
    )
    assert user.valid?
  end

  test "should require email" do
    user = User.new(
      password: "password123",
      password_confirmation: "password123",
      name: "Test User",
      user_type: :employee
    )
    assert_not user.valid?
    assert_includes user.errors[:email], "can't be blank"
  end

  test "should require valid email format" do
    user = User.new(
      email: "invalid_email",
      password: "password123",
      password_confirmation: "password123",
      name: "Test User",
      user_type: :employee
    )
    assert_not user.valid?
    assert_includes user.errors[:email], "is invalid"
  end

  test "should require unique email" do
    user = User.new(
      email: @user.email,
      password: "password123",
      password_confirmation: "password123",
      name: "Test User",
      user_type: :employee
    )
    assert_not user.valid?
    assert_includes user.errors[:email], "has already been taken"
  end

  test "should require password with minimum length" do
    user = User.new(
      email: "test@example.com",
      password: "short",
      password_confirmation: "short",
      name: "Test User",
      user_type: :employee
    )
    assert_not user.valid?
    assert_includes user.errors[:password], "is too short (minimum is 6 characters)"
  end

  test "should require password confirmation to match" do
    user = User.new(
      email: "test@example.com",
      password: "password123",
      password_confirmation: "different",
      name: "Test User",
      user_type: :employee
    )
    assert_not user.valid?
    assert_includes user.errors[:password_confirmation], "doesn't match Password"
  end

  # Enum user_type
  test "should have admin user_type" do
    admin_user = users(:admin)
    assert admin_user.admin?
    assert_not admin_user.employee?
    assert_equal 0, admin_user.user_type_before_type_cast
  end

  test "should have employee user_type" do
    employee_user = users(:employee)
    assert employee_user.employee?
    assert_not employee_user.admin?
    assert_equal 1, employee_user.user_type_before_type_cast
  end

  test "should accept valid user_type values" do
    user = User.new(
      email: "test@example.com",
      password: "password123",
      password_confirmation: "password123",
      name: "Test User"
    )
    
    user.user_type = :admin
    assert user.valid?
    
    user.user_type = :employee
    assert user.valid?
  end

  test "should reject invalid user_type values" do
    user = User.new(
      email: "test@example.com",
      password: "password123",
      password_confirmation: "password123",
      name: "Test User"
    )
    
    assert_raises(ArgumentError) do
      user.user_type = :invalid_type
    end
  end

  # Devise modules
  test "should be database authenticatable" do
    user = User.new(
      email: "test@example.com",
      password: "password123",
      password_confirmation: "password123",
      name: "Test User",
      user_type: :employee
    )
    assert user.respond_to?(:valid_password?)
  end

  test "should be registerable" do
    assert User.devise_modules.include?(:registerable)
  end

  test "should be recoverable" do
    assert User.devise_modules.include?(:recoverable)
  end

  test "should be rememberable" do
    assert User.devise_modules.include?(:rememberable)
  end

  test "should be validatable" do
    assert User.devise_modules.include?(:validatable)
  end

  # Métodos helper do enum
  test "admin? should return true for admin users" do
    admin_user = users(:admin)
    assert admin_user.admin?
  end

  test "admin? should return false for employee users" do
    employee_user = users(:employee)
    assert_not employee_user.admin?
  end

  test "employee? should return true for employee users" do
    employee_user = users(:employee)
    assert employee_user.employee?
  end

  test "employee? should return false for admin users" do
    admin_user = users(:admin)
    assert_not admin_user.employee?
  end

  # Validação de senha
  test "should authenticate with correct password" do
    user = User.create!(
      email: "test@example.com",
      password: "password123",
      password_confirmation: "password123",
      name: "Test User",
      user_type: :employee
    )
    assert user.valid_password?("password123")
  end

  test "should not authenticate with incorrect password" do
    user = User.create!(
      email: "test@example.com",
      password: "password123",
      password_confirmation: "password123",
      name: "Test User",
      user_type: :employee
    )
    assert_not user.valid_password?("wrongpassword")
  end
end
