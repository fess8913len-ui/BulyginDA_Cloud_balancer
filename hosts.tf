
#считываем данные об образе ОС
data "yandex_compute_image" "centos_stream_9" {
  family = "centos-stream-9-oslogin"
}

resource "yandex_compute_instance" "bastion" {
  name        = "bastion" #Имя ВМ в облачной консоли
  hostname    = "bastion" #формирует FDQN имя хоста, без hostname будет сгенрировано случаное имя.
  platform_id = "standard-v3"
  zone        = "ru-central1-a" #зона ВМ должна совпадать с зоной subnet!!!

  resources {
    cores         = 2
    memory        = 1
    core_fraction = 20
  }

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.centos_stream_9.image_id
      type     = "network-hdd"
      size     = 10
    }
  }

  metadata = {
    user-data          = file("./cloud-init.yml")
    serial-port-enable = 1
  }

  scheduling_policy { preemptible = true }

  network_interface {
    subnet_id          = yandex_vpc_subnet.develop_a.id #зона ВМ должна совпадать с зоной subnet!!!
    nat                = true
    security_group_ids = [yandex_vpc_security_group.LAN.id, yandex_vpc_security_group.bastion.id]
  }
}


resource "yandex_compute_instance" "web_a" {
  count = 2
  name        = "web-a${count.index}" #Имя ВМ в облачной консоли
  hostname    = "web-a${count.index}" #формирует FDQN имя хоста, без hostname будет сгенрировано случаное имя.
  platform_id = "standard-v3"
  zone        = "ru-central1-a" #зона ВМ должна совпадать с зоной subnet!!!


  resources {
    cores         = 2
    memory        = 1
    core_fraction = 20
  }

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.centos_stream_9.image_id
      type     = "network-hdd"
      size     = 10
    }
  }

  metadata = {
    user-data          = file("./cloud-init.yml")
    serial-port-enable = 1
  }

  scheduling_policy { preemptible = true }

  network_interface {
    subnet_id          = yandex_vpc_subnet.develop_a.id
    nat                = false
    security_group_ids = [yandex_vpc_security_group.LAN.id, yandex_vpc_security_group.web_sg.id]
  }
}



// Объединение хостов в группы



resource "yandex_lb_target_group" "my_tg" {
  name      = "my-target-group"
  dynamic "target" {
    for_each = yandex_compute_instance.web_a
    content {
	subnet_id = yandex_vpc_subnet.develop_a.id
	address = target.value.network_interface.0.ip_address
	    }
}
}


resource "yandex_lb_network_load_balancer" "my_nlb" {
  name = "my-network-load-balancer"

  listener {
    name = "my-listener"
    port = 80
    external_address_spec {
      ip_version = "ipv4"
    }
  }

  attached_target_group {
    target_group_id = yandex_lb_target_group.my_tg.id

    healthcheck {
      name = "http"
      http_options {
        port = 80
        path = "/ping"
      }
    }
  }
}


resource "local_file" "inventory" {
  filename = "./hosts.ini"
  content = <<-EOF
    [bastion]
    ${yandex_compute_instance.bastion.network_interface.0.nat_ip_address}

    [webservers]
    ${yandex_compute_instance.web_a[0].network_interface.0.ip_address}
    ${yandex_compute_instance.web_a[1].network_interface.0.ip_address}

    [webservers:vars]
    ansible_ssh_common_args='-o ProxyCommand="ssh -i ~/.ssh/foryandex -p 22 -W %h:%p -q user@${yandex_compute_instance.bastion.network_interface.0.nat_ip_address}"'
  EOF
}
