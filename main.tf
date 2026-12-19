terraform {
  required_version = ">= 1.4.0"
}
resource "terraform_data" "api_demo" {
  input = {
    environment = var.environment
    message = "my first automatic HCP terraform api run"
  }
}
resource "terraform_data" "api_test_second" {
  input = "My second API-driven deployment"
}