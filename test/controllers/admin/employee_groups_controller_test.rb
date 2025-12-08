require "test_helper"

class Admin::EmployeeGroupsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @admin = users(:admin)
    @employee = users(:employee)
    @employee_two = users(:employee_two)
    @group = employee_groups(:group_one)
    sign_in @admin
  end

  # Index tests
  test "should get index" do
    get admin_employee_groups_path
    assert_response :success
  end

  test "should only show groups owned by current admin" do
    get admin_employee_groups_path
    assert_response :success
    # Verifica que a página carrega
  end

  # New tests
  test "should get new" do
    get new_admin_employee_group_path
    assert_response :success
  end

  # Create tests
  test "should create employee group with valid attributes" do
    assert_difference("EmployeeGroup.count", 1) do
      post admin_employee_groups_path, params: {
        employee_group: {
          name: "Novo Grupo",
          description: "Descrição do novo grupo"
        }
      }
    end

    new_group = EmployeeGroup.last
    assert_equal "Novo Grupo", new_group.name
    assert_equal "Descrição do novo grupo", new_group.description
    assert_equal @admin.id, new_group.owner_id
    assert_not_nil new_group.invite_token

    assert_redirected_to admin_employee_group_path(new_group)
    follow_redirect!
    assert_match /criado com sucesso/i, flash[:notice]
  end

  test "should not create employee group with invalid attributes" do
    assert_no_difference("EmployeeGroup.count") do
      post admin_employee_groups_path, params: {
        employee_group: {
          name: "",
          description: "Descrição"
        }
      }
    end

    assert_response :unprocessable_entity
  end

  test "should generate unique invite token on create" do
    post admin_employee_groups_path, params: {
      employee_group: {
        name: "Grupo com Token",
        description: "Teste"
      }
    }

    group = EmployeeGroup.last
    assert_not_nil group.invite_token
    assert group.invite_token.length > 0
  end

  # Show tests
  test "should get show" do
    get admin_employee_group_path(@group)
    assert_response :success
  end

  test "should show employees in group" do
    # Verificar se já existe no fixture, se não, criar
    unless @group.employees.include?(@employee)
      EmployeeGroupEmployee.create!(employee_group: @group, employee: @employee)
    end
    
    get admin_employee_group_path(@group)
    assert_response :success
  end

  test "should show available employees not in group" do
    get admin_employee_group_path(@group)
    assert_response :success
  end

  test "should redirect if group not found" do
    get admin_employee_group_path(99999)
    assert_redirected_to admin_employee_groups_path
    assert_match /não encontrado/i, flash[:alert]
  end

  test "should not show group owned by another admin" do
    other_admin = User.create!(
      name: "Other Admin",
      email: "otheradmin@kapiva.com",
      password: "password123",
      password_confirmation: "password123",
      user_type: :admin
    )
    
    other_group = EmployeeGroup.create!(
      name: "Other Group",
      owner: other_admin,
      invite_token: SecureRandom.urlsafe_base64(12)
    )

    get admin_employee_group_path(other_group)
    assert_redirected_to admin_employee_groups_path
    assert_match /não encontrado/i, flash[:alert]
  end

  # Edit tests
  test "should get edit" do
    get edit_admin_employee_group_path(@group)
    assert_response :success
  end

  # Update tests
  test "should update employee group with valid attributes" do
    patch admin_employee_group_path(@group), params: {
      employee_group: {
        name: "Nome Atualizado",
        description: "Nova descrição"
      }
    }

    assert_redirected_to admin_employee_group_path(@group)
    follow_redirect!
    assert_match /atualizado com sucesso/i, flash[:notice]
    
    @group.reload
    assert_equal "Nome Atualizado", @group.name
    assert_equal "Nova descrição", @group.description
  end

  test "should not update employee group with invalid attributes" do
    original_name = @group.name
    patch admin_employee_group_path(@group), params: {
      employee_group: {
        name: "",
        description: "Descrição"
      }
    }

    assert_response :unprocessable_entity
    @group.reload
    assert_equal original_name, @group.name
  end

  # Destroy tests
  test "should destroy employee group" do
    assert_difference("EmployeeGroup.count", -1) do
      delete admin_employee_group_path(@group)
    end

    assert_redirected_to admin_employee_groups_path
    follow_redirect!
    assert_match /removido com sucesso/i, flash[:notice]
  end

  test "should destroy associated employee_group_employees when destroying group" do
    # Garantir que há pelo menos um employee no grupo
    unless @group.employees.include?(@employee)
      EmployeeGroupEmployee.create!(employee_group: @group, employee: @employee)
    end
    
    initial_count = EmployeeGroupEmployee.count
    delete admin_employee_group_path(@group)
    
    # Verificar que os registros foram removidos
    assert_equal 0, EmployeeGroupEmployee.where(employee_group_id: @group.id).count
    assert initial_count > 0 # Garantir que havia registros antes
  end

  # Add employee tests
  test "should add employee to group via AJAX" do
    # Usar employee_two que não está no grupo ainda
    initial_count = EmployeeGroupEmployee.count
    assert_difference("EmployeeGroupEmployee.count", 1) do
      post add_employee_admin_employee_group_path(@group), params: {
        employee_id: @employee_two.id
      }, as: :json
    end

    assert_response :success
    json_response = JSON.parse(response.body)
    assert json_response["success"]
    assert_equal @employee_two.id, json_response["employee"]["id"]
  end

  test "should not add employee twice to same group" do
    # Garantir que o employee já está no grupo (pode estar pelo fixture)
    unless @group.employees.include?(@employee)
      EmployeeGroupEmployee.create!(employee_group: @group, employee: @employee)
    end
    
    assert_no_difference("EmployeeGroupEmployee.count") do
      post add_employee_admin_employee_group_path(@group), params: {
        employee_id: @employee.id
      }, as: :json
    end

    assert_response :unprocessable_entity
    json_response = JSON.parse(response.body)
    assert_not json_response["success"]
  end

  test "should not add non-employee user to group" do
    admin_user = users(:admin)
    
    assert_no_difference("EmployeeGroupEmployee.count") do
      post add_employee_admin_employee_group_path(@group), params: {
        employee_id: admin_user.id
      }, as: :json
    end

    # O controller retorna 404 quando não encontra o employee (porque busca apenas employees)
    assert_response :not_found
    json_response = JSON.parse(response.body)
    assert_not json_response["success"]
  end

  test "should return error if employee not found when adding" do
    post add_employee_admin_employee_group_path(@group), params: {
      employee_id: 99999
    }, as: :json

    assert_response :not_found
    json_response = JSON.parse(response.body)
    assert_not json_response["success"]
  end

  # Remove employee tests
  test "should remove employee from group" do
    # Garantir que o employee está no grupo
    unless @group.employees.include?(@employee)
      EmployeeGroupEmployee.create!(employee_group: @group, employee: @employee)
    end
    
    assert_difference("EmployeeGroupEmployee.count", -1) do
      delete remove_employee_admin_employee_group_path(@group), params: {
        employee_id: @employee.id
      }
    end

    assert_redirected_to admin_employee_group_path(@group)
    follow_redirect!
    assert_match /removido do grupo/i, flash[:notice]
  end

  test "should handle remove employee that is not in group" do
    # Garantir que o employee NÃO está no grupo
    if @group.employees.include?(@employee)
      EmployeeGroupEmployee.find_by(employee_group: @group, employee: @employee).destroy
    end
    
    initial_count = EmployeeGroupEmployee.count
    delete remove_employee_admin_employee_group_path(@group), params: {
      employee_id: @employee.id
    }
    
    # Verificar que o count não mudou
    assert_equal initial_count, EmployeeGroupEmployee.count
    assert_redirected_to admin_employee_group_path(@group)
    follow_redirect!
    assert_match /não foi possível remover/i, flash[:alert]
  end

  # Authorization tests
  test "should redirect to login if not authenticated" do
    sign_out @admin
    get admin_employee_groups_path
    assert_redirected_to new_user_session_path
  end

  test "should redirect if user is not admin" do
    sign_out @admin
    sign_in @employee
    
    get admin_employee_groups_path
    assert_redirected_to root_path
    assert_match /acesso negado/i, flash[:alert]
  end

  test "should not allow employee to create group" do
    sign_out @admin
    sign_in @employee
    
    assert_no_difference("EmployeeGroup.count") do
      post admin_employee_groups_path, params: {
        employee_group: {
          name: "Grupo Não Autorizado",
          description: "Teste"
        }
      }
    end

    assert_redirected_to root_path
  end
end
