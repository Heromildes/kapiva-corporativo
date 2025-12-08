require "test_helper"

class Admin::TrailsControllerTest < ActionDispatch::IntegrationTest
  test "should get index" do
    get admin_trails_index_url
    assert_response :success
  end

  test "should get new" do
    get admin_trails_new_url
    assert_response :success
  end

  test "should get create" do
    get admin_trails_create_url
    assert_response :success
  end

  test "should get edit" do
    get admin_trails_edit_url
    assert_response :success
  end

  test "should get update" do
    get admin_trails_update_url
    assert_response :success
  end

  test "should get destroy" do
    get admin_trails_destroy_url
    assert_response :success
  end

  test "should get show" do
    get admin_trails_show_url
    assert_response :success
  end

  test "should get generate_api" do
    get admin_trails_generate_api_url
    assert_response :success
  end
end
