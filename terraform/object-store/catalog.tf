locals {
  argo_catalog = "${path.module}/../../argocd/catalog"

  catalog = {
    for file in fileset(local.argo_catalog, "**/*.yaml") :
    file => yamldecode(file("${local.argo_catalog}/${file}"))
  }

  garage_entry     = local.catalog["platform/garage.yaml"]
  garage_namespace = lookup(local.garage_entry, "namespace", local.garage_entry.name)
  s3_endpoint      = "http://${local.garage_entry.name}.${local.garage_namespace}.svc.cluster.local:3900"

  consumers = {
    for file, config in local.catalog :
    config.name => {
      namespace = lookup(config, "namespace", config.name)
      buckets   = config.objectStore.buckets
    }
    if can(config.objectStore)
  }

  buckets = merge([
    for app, consumer in local.consumers : {
      for bucket in consumer.buckets :
      "${app}/${bucket}" => {
        app    = app
        bucket = bucket
        alias  = "${app}-${bucket}"
      }
    }
  ]...)
}

check "bucket_names" {
  assert {
    condition = alltrue([
      for entry in values(local.buckets) :
      can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", entry.alias))
    ])
    error_message = "Bucket names must combine with the app name into a valid S3 bucket name (lowercase letters, digits and hyphens, 3 to 63 characters)."
  }
}
