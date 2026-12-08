locals {
  oidc_issuer_host = "oidc.${local.cluster_domain}"
  oidc_issuer_url  = "https://${local.oidc_issuer_host}"

  # Paths match service-account-issuer and service-account-jwks-uri in bootstrap/talos/patches/oidc.yaml
  oidc_documents = {
    ".well-known/openid-configuration" = jsonencode({
      issuer                                = local.oidc_issuer_url
      jwks_uri                              = "${local.oidc_issuer_url}/openid/v1/jwks"
      authorization_endpoint                = "urn:kubernetes:programmatic_authorization"
      response_types_supported              = ["id_token"]
      subject_types_supported               = ["public"]
      id_token_signing_alg_values_supported = ["RS256"]
      claims_supported                      = ["sub", "iss"]
    })

    "openid/v1/jwks" = file("${path.module}/oidc/jwks.json")
  }
}

resource "aws_s3_bucket" "oidc" {
  bucket = "${var.prefix_slug}-k8s-oidc"
}

resource "aws_s3_bucket_public_access_block" "oidc" {
  bucket = aws_s3_bucket.oidc.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_object" "oidc" {
  for_each = local.oidc_documents

  bucket       = aws_s3_bucket.oidc.id
  key          = each.key
  content      = each.value
  content_type = "application/json"

  # Bounds how long CloudFront serves a superseded JWKS after a key rotation
  cache_control = "max-age=300"
}

data "aws_iam_policy_document" "oidc_bucket" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.oidc.arn}/*"]

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [aws_cloudfront_distribution.oidc.arn]
    }
  }
}

resource "aws_s3_bucket_policy" "oidc" {
  bucket = aws_s3_bucket.oidc.id
  policy = data.aws_iam_policy_document.oidc_bucket.json

  depends_on = [aws_s3_bucket_public_access_block.oidc]
}

resource "aws_acm_certificate" "oidc" {
  provider = aws.us_east_1

  domain_name       = local.oidc_issuer_host
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_route53_record" "oidc_certificate_validation" {
  for_each = {
    for option in aws_acm_certificate.oidc.domain_validation_options : option.domain_name => option
  }

  zone_id = data.aws_route53_zone.k8s.zone_id
  name    = each.value.resource_record_name
  type    = each.value.resource_record_type
  ttl     = 300
  records = [each.value.resource_record_value]
}

resource "aws_acm_certificate_validation" "oidc" {
  provider = aws.us_east_1

  certificate_arn         = aws_acm_certificate.oidc.arn
  validation_record_fqdns = [for record in aws_route53_record.oidc_certificate_validation : record.fqdn]
}

resource "aws_cloudfront_origin_access_control" "oidc" {
  name                              = aws_s3_bucket.oidc.bucket
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

data "aws_cloudfront_cache_policy" "caching_optimized" {
  name = "Managed-CachingOptimized"
}

resource "aws_cloudfront_distribution" "oidc" {
  enabled         = true
  is_ipv6_enabled = true
  comment         = "Kubernetes service account issuer"
  aliases         = [local.oidc_issuer_host]

  # Flat-rate pricing plans reject restricted price classes
  price_class = "PriceClass_All"

  origin {
    origin_id                = "oidc"
    domain_name              = aws_s3_bucket.oidc.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.oidc.id
  }

  default_cache_behavior {
    target_origin_id       = "oidc"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    viewer_protocol_policy = "https-only"
    cache_policy_id        = data.aws_cloudfront_cache_policy.caching_optimized.id
    compress               = true
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    acm_certificate_arn      = aws_acm_certificate_validation.oidc.certificate_arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }

  web_acl_id = aws_wafv2_web_acl.oidc.arn
}

# Required by the flat-rate pricing plan
resource "aws_wafv2_web_acl" "oidc" {
  provider = aws.us_east_1

  name  = aws_s3_bucket.oidc.bucket
  scope = "CLOUDFRONT"

  default_action {
    allow {}
  }

  visibility_config {
    cloudwatch_metrics_enabled = false
    metric_name                = aws_s3_bucket.oidc.bucket
    sampled_requests_enabled   = false
  }
}

import {
  to = aws_pricingplanmanager_subscription.oidc
  id = "arn:aws:pricingplanmanager::891152304175:subscription:sub_3NC97WEIXL0GDadVydM8xqM9TYr"
}

# Free tier has no overage charges, which caps the cost of request floods against the public issuer
resource "aws_pricingplanmanager_subscription" "oidc" {
  provider = aws.us_east_1

  plan_family = "CloudFront"
  plan_tier   = "FREE"

  resource_arns = [
    aws_cloudfront_distribution.oidc.arn,
    aws_wafv2_web_acl.oidc.arn,
  ]
}

resource "aws_route53_record" "oidc" {
  zone_id = data.aws_route53_zone.k8s.zone_id
  name    = local.oidc_issuer_host
  type    = "CNAME"
  ttl     = 300
  records = [aws_cloudfront_distribution.oidc.domain_name]

  # Takes over a record of the same name and type created outside Terraform
  allow_overwrite = true
}
