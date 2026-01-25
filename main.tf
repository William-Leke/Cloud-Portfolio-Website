# Project to Host a static website on AWS S3

provider "aws" {
  region = "us-east-2"
}

# S3 bucket for website hosting
resource "aws_s3_bucket" "website_bucket" {
  bucket = "my-cloud-portfolio-website-bucket"  

}

# S3 bucket policy to allow public read access
resource "aws_s3_bucket_public_access_block" "block_public_access" {
  bucket = aws_s3_bucket.website_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
  
}

# S3 bucket policy 
resource "aws_s3_bucket_policy" "allow_CloudFront_access" {
  bucket = aws_s3_bucket.website_bucket.id
  depends_on = [aws_s3_bucket_public_access_block.block_public_access]
 policy = jsonencode({
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowCloudFrontServicePrincipal",
      "Effect": "Allow",
      "Principal": {
        "Service": "cloudfront.amazonaws.com"
      },
      "Action": "s3:GetObject",
      "Resource": "${aws_s3_bucket.website_bucket.arn}/*",
      "Condition": {
        "StringEquals": {
          "AWS:SourceArn": aws_cloudfront_distribution.website_distribution.arn
        }
      }
    },
    {
      "Sid": "AllowCloudFrontListBucket",
      "Effect": "Allow",
      "Principal": {
        "Service": "cloudfront.amazonaws.com"
      },
      "Action": "s3:ListBucket",
      "Resource": aws_s3_bucket.website_bucket.arn,
      "Condition": {
        "StringEquals": {
          "AWS:SourceArn": aws_cloudfront_distribution.website_distribution.arn
        }
      }
    }
  ]
  })
}

# CloudFront Origin Access Control for S3
resource "aws_cloudfront_origin_access_control" "oac" {
  name                              = "demo-oac"
  description                       = "Example Policy"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# S3 Object with ETag using filemd5() function
resource "aws_s3_object" "object" {
  for_each = fileset("${path.module}/www", "**/*") # Adjust the path as needed
  bucket = aws_s3_bucket.website_bucket.id # Adjust the bucket reference as needed
  key    = each.value # The path within the bucket
  source = "${path.module}/www/${each.value}" # Local file path
  etag = filemd5("${path.module}/www/${each.value}") # ETag for cache validation
  content_type = lookup({
    "html" = "text/html",
    "css"  = "text/css",
    "js"   = "application/javascript",
    "png"  = "image/png",
    "jpg"  = "image/jpeg",
    "jpeg" = "image/jpeg",
    "gif"  = "image/gif",
    "svg"  = "image/svg+xml"
  }, split(".", each.value)[length(split(".", each.value)) - 1], "application/octet-stream")
}

# CloudFront Distribution for the S3 bucket
resource "aws_cloudfront_distribution" "website_distribution" {
  origin {
    domain_name = aws_s3_bucket.website_bucket.bucket_regional_domain_name
    origin_id   = local.origin_id   
    origin_access_control_id = aws_cloudfront_origin_access_control.oac.id
  } 
  enabled             = true
  is_ipv6_enabled     = true
  comment            = "CloudFront Distribution for S3 Website"
  default_root_object = "index.html"

  default_cache_behavior {
    allowed_methods  = ["GET", "HEAD"]
    cached_methods   = ["GET", "HEAD"]
    target_origin_id = local.origin_id

    forwarded_values {
      query_string = false
      cookies {
        forward = "none"
      }
    }

    viewer_protocol_policy = "redirect-to-https"
    min_ttl                = 0
    default_ttl            = 3600
    max_ttl                = 86400
  }
  price_class = "PriceClass_100"

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }
  viewer_certificate {
    cloudfront_default_certificate = true
  }
}

# Output the CloudFront domain name
output "cloudfront_domain_name" {
  value = aws_cloudfront_distribution.website_distribution.domain_name
}
