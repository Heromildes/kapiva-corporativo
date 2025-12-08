require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  def setup
    @user = users(:employee)
  end

  test "should get index when authenticated" do
    sign_in @user
    get home_index_url
    assert_response :success
  end

  test "should redirect to login when not authenticated" do
    get home_index_url
    assert_redirected_to new_user_session_path
  end
end
