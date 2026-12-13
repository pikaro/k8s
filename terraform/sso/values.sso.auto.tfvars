branding = {
  title = "authentik"
}

certificate = {
  common_name  = "sso.d-reis.com"
  organization = "d-reis.com"
}

users = {
  root = {
    name  = "Root User"
    email = "root@d-reis.com"
    groups = [
      "superusers",
      "global-admins",
    ]
  }

  pikaro = {
    name  = "David Reis"
    email = "post@d-reis.com"
    groups = [
      "global-users",
      "personal-mcp-users",
    ]
  }

  work = {
    name  = "David Reis"
    email = "work@d-reis.com"
    groups = [
      "openproject-users",
      "memos-users",
    ]
  }

  agent-personal = {
    name  = "Agent Personal"
    email = "agent-personal@d-reis.com"
    path  = "agents"
    groups = [
      "memos-users",
      "openproject-users",
    ]
  }

  agent-work = {
    name  = "Agent Work"
    email = "agent-work@d-reis.com"
    path  = "agents"
    groups = [
      "memos-users",
      "openproject-users",
    ]
  }
}

groups = {
  superusers = {
    superuser = true
  }

  global-admins = {}
  global-users  = {}

  personal-mcp-users = {}
  openproject-users  = {}
}

custom_group_properties = {
  is_global_admin = {
    groups = ["global-admins"]
  }
}
