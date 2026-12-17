variable "name" {
  type     = string
  nullable = false
  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", var.name))
    error_message = "Use 3-63 lowercase letters, digits or hyphens, beginning and ending with a letter or digit."
  }
}

variable "workspace_id" {
  type     = string
  nullable = false
}

variable "display_name" {
  type     = string
  nullable = false
}

variable "endpoints" {
  type = list(object({
    id        = string
    namespace = string
    url       = string
  }))
  nullable = false
}

variable "allow_list" {
  type     = list(string)
  nullable = false
}

variable "block_list" {
  type     = list(string)
  nullable = false
}
