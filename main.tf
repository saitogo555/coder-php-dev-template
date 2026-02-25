terraform {
  required_providers {
    coder = {
      source = "coder/coder"
    }
    docker = {
      source = "kreuzwerker/docker"
    }
  }
}

provider "coder" {}
provider "docker" {}

data "coder_workspace_owner" "me" {}
data "coder_provisioner" "me" {}
data "coder_workspace" "me" {}

resource "coder_agent" "main" {
  arch = data.coder_provisioner.me.arch
  os   = "linux"
}

resource "docker_network" "workspace" {
  name = "coder-workspace-${data.coder_workspace.me.id}"
}

resource "docker_volume" "data" {
  name = "coder-data-${data.coder_workspace.me.id}"

  lifecycle {
    ignore_changes = all
  }
}

resource "docker_volume" "mariadb" {
  name = "coder-mariadb-${data.coder_workspace.me.id}"

  lifecycle {
    ignore_changes = all
  }
}

resource "docker_image" "ubuntu" {
  name = "coder-ubuntu-${data.coder_workspace.me.id}"
  build {
    context    = abspath("${path.module}/ubuntu")
    dockerfile = "Dockerfile"
  }
}

resource "docker_image" "php" {
  name = "coder-php-${data.coder_workspace.me.id}"
  build {
    context    = abspath("${path.module}/php")
    dockerfile = "Dockerfile"
  }
}

resource "docker_container" "ubuntu" {
  count       = data.coder_workspace.me.start_count
  name        = "coder-ubuntu-${data.coder_workspace.me.id}"
  image       = docker_image.ubuntu.name
  entrypoint  = ["sh", "-c", coder_agent.main.init_script]
  working_dir = "/home/coder/workspace"

  env = [
    "CODER_AGENT_TOKEN=${coder_agent.main.token}",
  ]

  networks_advanced {
    name    = docker_network.workspace.name
  }

  volumes {
    volume_name    = docker_volume.data.name
    container_path = "/home/coder/workspace"
  }
}

resource "docker_container" "php" {
  count        = data.coder_workspace.me.start_count
  name         = "coder-php-${data.coder_workspace.me.id}"
  image        = docker_image.php.name
  command      = ["apache2-foreground"]
  network_mode = "container:${one(docker_container.ubuntu).name}"
  depends_on   = [docker_container.ubuntu]

  volumes {
    volume_name    = docker_volume.data.name
    container_path = "/var/www/html"
  }
}

resource "docker_container" "mariadb" {
  count        = data.coder_workspace.me.start_count
  name         = "coder-mariadb-${data.coder_workspace.me.id}"
  image        = "mariadb:lts"
  network_mode = "container:${one(docker_container.ubuntu).name}"
  env = [
    "MARIADB_ROOT_PASSWORD=root",
    "MARIADB_DATABASE=php-dev",
  ]

  volumes {
    volume_name    = docker_volume.mariadb.name
    container_path = "/var/lib/mysql"
  }
}

resource "docker_container" "phpmyadmin" {
  count = data.coder_workspace.me.start_count
  name  = "coder-phpmyadmin-${data.coder_workspace.me.id}"
  image = "phpmyadmin:latest"

  networks_advanced {
    name    = docker_network.workspace.name
  }

  env = [
    "PMA_ARBITRARY=1",
    "PMA_HOST=${one(docker_container.ubuntu).name}",
    "PMA_USER=root",
    "PMA_PASSWORD=root",
  ]
}

resource "docker_container" "proxy" {
  count        = data.coder_workspace.me.start_count
  name         = "coder-proxy-${data.coder_workspace.me.id}"
  image        = "alpine/socat"
  network_mode = "container:${one(docker_container.ubuntu).name}"
  depends_on = [
    docker_container.ubuntu,
    docker_container.phpmyadmin
  ]
  command = ["tcp-listen:8081,fork,reuseaddr", "tcp:${one(docker_container.phpmyadmin).name}:80"]
}

resource "coder_app" "apache" {
  agent_id     = coder_agent.main.id
  slug         = "apache"
  display_name = "Apache"
  icon         = "https://iconape.com/wp-content/files/tq/370543/svg/apache-logo-icon-png-svg.png"
  url          = "http://localhost:80"
  subdomain    = true
  share        = "owner"
  order        = 3
  depends_on = [
    docker_container.ubuntu,
    docker_container.php
  ]

  healthcheck {
    url       = "http://localhost:80/"
    interval  = 5
    threshold = 6
  }
}

resource "coder_app" "phpmyadmin" {
  agent_id     = coder_agent.main.id
  slug         = "phpmyadmin"
  display_name = "phpMyAdmin"
  icon         = "https://upload.wikimedia.org/wikipedia/commons/9/95/PhpMyAdmin_logo.png"
  url          = "http://localhost:8081/"
  subdomain    = true
  share        = "owner"
  order        = 4
  depends_on = [
    docker_container.mariadb,
    docker_container.phpmyadmin,
  ]

  healthcheck {
    url       = "http://localhost:8081/"
    interval  = 5
    threshold = 6
  }
}

module "code-server" {
  count     = data.coder_workspace.me.start_count
  source    = "registry.coder.com/coder/code-server/coder"
  version   = "~> 1.0"
  agent_id  = coder_agent.main.id
  folder    = "/home/coder/workspace"
  subdomain = true
  order     = 1
}

module "filebrowser" {
  count     = data.coder_workspace.me.start_count
  source    = "registry.coder.com/coder/filebrowser/coder"
  version   = "~> 1.0"
  agent_id  = coder_agent.main.id
  folder    = "/home/coder/workspace"
  subdomain = true
  order     = 2
}
