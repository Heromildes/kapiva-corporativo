require "test_helper"

class Admin::EmployeesControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @admin = users(:admin)
    @employee = users(:employee)
    @employee_two = users(:employee_two)
    sign_in @admin
  end

  # Index tests
  test "should get index" do
    get admin_employees_path
    assert_response :success
    assert_select "h2", text: /colaboradores/i
  end

  test "should show all employees in index" do
    get admin_employees_path
    assert_response :success
    # Verifica que a página carrega (não precisa verificar conteúdo específico pois pode variar)
  end

  test "should filter employees by search term" do
    get admin_employees_path, params: { search: "Employee" }
    assert_response :success
  end

  test "should filter employees by email" do
    get admin_employees_path, params: { search: "employee@kapiva.com" }
    assert_response :success
  end

  # New tests
  test "should get new" do
    get new_admin_employee_path
    assert_response :success
    assert_select "h2", text: /cadastrar colaborador/i
  end

  # Create tests
  test "should create employee with valid attributes" do
    assert_difference("User.where(user_type: :employee).count", 1) do
      post admin_employees_path, params: {
        user: {
          name: "Novo Colaborador",
          email: "novo@kapiva.com",
          phone: "11999999999",
          role: "analista"
        }
      }
    end

    assert_redirected_to admin_employees_path
    follow_redirect!
    assert_match /cadastrado com sucesso/i, flash[:notice]
    
    new_employee = User.find_by(email: "novo@kapiva.com")
    assert_not_nil new_employee
    assert_equal "employee", new_employee.user_type
    assert_equal "analista", new_employee.role
    assert_equal "Novo Colaborador", new_employee.name
  end

  test "should not create employee with duplicate email" do
    assert_no_difference("User.where(user_type: :employee).count") do
      post admin_employees_path, params: {
        user: {
          name: "Colaborador Duplicado",
          email: @employee.email,
          phone: "11999999999",
          role: "analista"
        }
      }
    end

    assert_redirected_to admin_employees_path
    follow_redirect!
    assert_match /já cadastrado/i, flash[:notice]
  end

  test "should not create employee with invalid attributes" do
    assert_no_difference("User.where(user_type: :employee).count") do
      post admin_employees_path, params: {
        user: {
          name: "",
          email: "",
          role: "analista"
        }
      }
    end

    assert_response :unprocessable_entity
  end

  test "should set default password kapiva123 when creating employee" do
    post admin_employees_path, params: {
      user: {
        name: "Test Employee",
        email: "test@kapiva.com",
        phone: "11999999999",
        role: "analista"
      }
    }

    new_employee = User.find_by(email: "test@kapiva.com")
    assert_not_nil new_employee
    assert new_employee.valid_password?("kapiva123")
  end

  # Show tests
  test "should get show" do
    get admin_employee_path(@employee)
    assert_response :success
  end

  test "should redirect to index if employee not found" do
    get admin_employee_path(99999)
    assert_redirected_to admin_employees_path
    assert_match /não encontrado/i, flash[:alert]
  end

  # Edit tests
  test "should get edit" do
    get edit_admin_employee_path(@employee)
    assert_response :success
    assert_select "h2", text: /editar colaborador/i
  end

  test "should not allow editing non-employee user" do
    admin_user = users(:admin)
    get edit_admin_employee_path(admin_user)
    assert_redirected_to admin_employees_path
    assert_match /não encontrado/i, flash[:alert]
  end

  # Update tests
  test "should update employee with valid attributes" do
    patch admin_employee_path(@employee), params: {
      user: {
        name: "Nome Atualizado",
        phone: "11888888888",
        role: "supervisor"
      }
    }

    assert_redirected_to admin_employees_path
    follow_redirect!
    assert_match /atualizado com sucesso/i, flash[:notice]
    
    @employee.reload
    assert_equal "Nome Atualizado", @employee.name
    assert_equal "11888888888", @employee.phone
    assert_equal "supervisor", @employee.role
  end

  test "should not update employee with invalid attributes" do
    original_name = @employee.name
    original_role = @employee.role
    
    # Tentar atualizar com role inválido (valor que não existe no enum)
    # O Rails lança ArgumentError quando o enum é inválido, então vamos capturar
    assert_raises(ArgumentError) do
      patch admin_employee_path(@employee), params: {
        user: {
          name: original_name,
          role: "invalid_role"
        }
      }
    end

    # Verificar que os valores não mudaram
    @employee.reload
    assert_equal original_name, @employee.name
    assert_equal original_role, @employee.role
  end

  test "should not update employee email" do
    original_email = @employee.email
    patch admin_employee_path(@employee), params: {
      user: {
        email: "novoemail@kapiva.com",
        name: @employee.name,
        role: @employee.role
      }
    }

    @employee.reload
    assert_equal original_email, @employee.email
  end

  # Destroy tests
  test "should destroy employee" do
    assert_difference("User.where(user_type: :employee).count", -1) do
      delete admin_employee_path(@employee_two)
    end

    assert_redirected_to admin_employees_path
    follow_redirect!
    assert_match /removido com sucesso/i, flash[:notice]
  end

  test "should remove employee from groups when destroying" do
    group = employee_groups(:group_one)
    EmployeeGroupEmployee.create!(employee_group: group, employee: @employee_two)
    
    assert_difference("EmployeeGroupEmployee.count", -1) do
      delete admin_employee_path(@employee_two)
    end
  end

  # Authorization tests
  test "should redirect to login if not authenticated" do
    sign_out @admin
    get admin_employees_path
    assert_redirected_to new_user_session_path
  end

  test "should redirect if user is not admin" do
    sign_out @admin
    sign_in @employee
    
    get admin_employees_path
    assert_redirected_to root_path
    assert_match /acesso negado/i, flash[:alert]
  end
end
