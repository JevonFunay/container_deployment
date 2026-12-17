output "instance_id" {
  description = "ID EC2 Minikube baru"
  value       = aws_instance.k8s_server.id
}

output "public_ip" {
  description = "IP publik yang aktif pada EC2"
  value       = var.elastic_ip != "" ? var.elastic_ip : aws_instance.k8s_server.public_ip
}

output "app_url" {
  description = "URL aplikasi setelah otomatisasi selesai (~5-7 menit)"
  value       = "https://imel.fti.ukdw.ac.id"
}
