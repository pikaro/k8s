resource "garage_bucket" "app" {
  for_each = local.buckets

  global_alias = each.value.alias
}

resource "garage_key" "app" {
  for_each = local.consumers

  name = each.key
}

resource "garage_bucket_permission" "app" {
  for_each = local.buckets

  bucket_id     = garage_bucket.app[each.key].id
  access_key_id = garage_key.app[each.value.app].id
  read          = true
  write         = true
}

resource "kubernetes_secret_v1" "app" {
  for_each = local.consumers

  metadata {
    name      = "${each.key}-object-store"
    namespace = each.value.namespace
    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
      "app.kubernetes.io/component"  = "object-store"
    }
  }

  data = merge(
    {
      AWS_ACCESS_KEY_ID     = garage_key.app[each.key].id
      AWS_SECRET_ACCESS_KEY = garage_key.app[each.key].secret_access_key
      AWS_REGION            = var.s3_region
      AWS_ENDPOINT_URL      = local.s3_endpoint
    },
    {
      for bucket in each.value.buckets :
      "BUCKET_${upper(replace(bucket, "-", "_"))}" => garage_bucket.app["${each.key}/${bucket}"].global_alias
    },
  )

  type = "Opaque"
}
