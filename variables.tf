variable "cloud_id" {
  type    = string
  default = "b1g0iehkum6reld5s93t"
}
variable "folder_id" {
  type    = string
  default = "b1g0sds3th33cjsnpbhp"
}
variable "flow" {
  type    = string
  default = "24-01"
}
variable "test" {
  type = map(number)
  default = {
    cores         = 2
    memory        = 1
    core_fraction = 20
  }
}