require "test_helper"

class UserSessionsTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  def setup
    @admin = users(:admin)
    @employee = users(:employee)
  end

  # Teste de login bem-sucedido
  test "should login with valid credentials" do
    post user_session_path, params: {
      user: {
        email: @employee.email,
        password: "password123"
      }
    }
    
    assert_redirected_to root_path
    follow_redirect!
    assert_response :success
    assert_equal "Signed in successfully.", flash[:notice]
  end

  test "should login admin user with valid credentials" do
    post user_session_path, params: {
      user: {
        email: @admin.email,
        password: "password123"
      }
    }
    
    assert_redirected_to root_path
    follow_redirect!
    assert_response :success
  end

  test "should login employee user with valid credentials" do
    post user_session_path, params: {
      user: {
        email: @employee.email,
        password: "password123"
      }
    }
    
    assert_redirected_to root_path
    follow_redirect!
    assert_response :success
  end

  # Teste de login com credenciais inválidas
  test "should not login with invalid email" do
    post user_session_path, params: {
      user: {
        email: "nonexistent@example.com",
        password: "password123"
      }
    }
    
    assert_response :unprocessable_entity
    assert_nil flash[:notice]
    assert_select "div", text: /Invalid Email or password/i
  end

  test "should not login with invalid password" do
    post user_session_path, params: {
      user: {
        email: @employee.email,
        password: "wrongpassword"
      }
    }
    
    assert_response :unprocessable_entity
    assert_nil flash[:notice]
    assert_select "div", text: /Invalid Email or password/i
  end

  test "should not login with empty email" do
    post user_session_path, params: {
      user: {
        email: "",
        password: "password123"
      }
    }
    
    assert_response :unprocessable_entity
    assert_nil flash[:notice]
  end

  test "should not login with empty password" do
    post user_session_path, params: {
      user: {
        email: @employee.email,
        password: ""
      }
    }
    
    assert_response :unprocessable_entity
    assert_nil flash[:notice]
  end

  # Teste de acesso à página de login
  test "should get login page" do
    get new_user_session_path
    assert_response :success
    assert_select "form[action=?]", user_session_path
  end

  # Teste de logout
  test "should logout successfully" do
    sign_in @employee
    
    delete destroy_user_session_path
    
    assert_redirected_to root_path
    
    # Verificar que após logout, o usuário não pode acessar páginas protegidas
    get home_index_path
    assert_redirected_to new_user_session_path
  end

  # Teste de redirecionamento após login
  test "should redirect to root after login" do
    post user_session_path, params: {
      user: {
        email: @employee.email,
        password: "password123"
      }
    }
    
    assert_redirected_to root_path
  end

  # Teste de sessão persistente
  test "should maintain session after login" do
    post user_session_path, params: {
      user: {
        email: @employee.email,
        password: "password123"
      }
    }
    
    follow_redirect!
    
    # Tentar acessar uma página protegida
    get home_index_path
    assert_response :success
  end

  # Teste de acesso não autenticado
  test "should redirect to login when accessing protected page without authentication" do
    get home_index_path
    assert_redirected_to new_user_session_path
  end

  # Teste de remember me (opcional, mas Devise tem esse módulo)
  test "should login with remember me option" do
    post user_session_path, params: {
      user: {
        email: @employee.email,
        password: "password123",
        remember_me: "1"
      }
    }
    
    assert_redirected_to root_path
    follow_redirect!
    assert_response :success
  end
end

