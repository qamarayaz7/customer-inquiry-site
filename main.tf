#  AWS S3 Bucket for hosting the static website
resource "aws_s3_bucket" "site_bucket" {
  bucket = "customer-inquiry-site-2772"
}
#  AWS S3 Bucket Website Configuration
resource "aws_s3_bucket_website_configuration" "website" {
  bucket = aws_s3_bucket.site_bucket.id

  index_document {
    suffix = "index.html"
  }
}
#  AWS S3 Bucket Public Access Block Configuration
resource "aws_s3_bucket_public_access_block" "public_access" {
  bucket = aws_s3_bucket.site_bucket.id

  block_public_acls   = false
  block_public_policy = false
}
#  AWS S3 Bucket Policy for public access
resource "aws_s3_bucket_policy" "public_policy" {
  bucket = aws_s3_bucket.site_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = "*"
      Action    = "s3:GetObject"
      Resource  = "arn:aws:s3:::${aws_s3_bucket.site_bucket.id}/*"
    }]
  })
}
#  AWS DynamoDB Table for storing reviews
resource "aws_dynamodb_table" "reviews_table" {
  name         = "reviews-table"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "review_id"

  attribute {
    name = "review_id"
    type = "S"
  }

  tags = {
    Project = "reviews-backend"
  }
}

#  AWS IAM Role for Lambda Function
resource "aws_iam_role" "lambda_role" {
  name = "reviews-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = {
        Service = "lambda.amazonaws.com"
      }
    }]
  })
}

#  AWS IAM Role Policy for Lambda Function
resource "aws_iam_role_policy" "lambda_policy" {
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "dynamodb:PutItem",
          "dynamodb:Scan"
        ]
        Resource = aws_dynamodb_table.reviews_table.arn
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "*"
      }
    ]
  })
}


#  AWS Lambda Function for handling reviews
resource "aws_lambda_function" "reviews_lambda" {
  function_name = "reviews-handler"
  role          = aws_iam_role.lambda_role.arn
  handler       = "lambda_function.lambda_handler"
  runtime       = "python3.10"
  filename      = "lambda_function.zip"

  source_code_hash = filebase64sha256("lambda_function.zip")
}





 #################  AWS API Gateway #################

#  AWS API Gateway REST API
resource "aws_api_gateway_rest_api" "reviews_api" {
    name        = "reviews-api"
    description = "API for handling customer reviews"
    }

#  AWS API Gateway Resource
resource "aws_api_gateway_resource" "reviews_resource" {
    rest_api_id = aws_api_gateway_rest_api.reviews_api.id
    parent_id   = aws_api_gateway_rest_api.reviews_api.root_resource_id
    path_part   = "reviews"
    }

#  AWS API Gateway POST Method
resource "aws_api_gateway_method" "post_method" {
    rest_api_id   = aws_api_gateway_rest_api.reviews_api.id
    resource_id   = aws_api_gateway_resource.reviews_resource.id
    http_method   = "POST"
    authorization = "NONE"
    }

#  AWS API Gateway GET Method
resource "aws_api_gateway_method" "get_method" {
    rest_api_id   = aws_api_gateway_rest_api.reviews_api.id
    resource_id   = aws_api_gateway_resource.reviews_resource.id
    http_method   = "GET"
    authorization = "NONE"
    }

#  AWS API Gateway Integration
resource "aws_api_gateway_integration" "post_lambda_integration" {
    rest_api_id = aws_api_gateway_rest_api.reviews_api.id
    resource_id = aws_api_gateway_resource.reviews_resource.id
    http_method = aws_api_gateway_method.post_method.http_method

    integration_http_method = "POST"
    type                    = "AWS_PROXY"
    uri                     = aws_lambda_function.reviews_lambda.invoke_arn
    }

resource "aws_api_gateway_integration" "get_lambda_integration" {
  rest_api_id = aws_api_gateway_rest_api.reviews_api.id
  resource_id = aws_api_gateway_resource.reviews_resource.id
  http_method = aws_api_gateway_method.get_method.http_method

  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.reviews_lambda.invoke_arn
}

    # aws_lambda_permission to allow API Gateway to invoke the Lambda function
resource "aws_lambda_permission" "api_gateway_permission" {
    statement_id  = "AllowAPIGatewayInvoke"
    action        = "lambda:InvokeFunction"
    function_name = aws_lambda_function.reviews_lambda.function_name
    principal     = "apigateway.amazonaws.com"

    source_arn = "${aws_api_gateway_rest_api.reviews_api.execution_arn}/*/*"
    }

#  AWS API Gateway Deployment
resource "aws_api_gateway_deployment" "api_deployment" {
  rest_api_id = aws_api_gateway_rest_api.reviews_api.id

  depends_on = [
    aws_api_gateway_integration.post_lambda_integration,
    aws_api_gateway_integration.get_lambda_integration
  ]
}

resource "aws_api_gateway_stage" "prod" {
  deployment_id = aws_api_gateway_deployment.api_deployment.id
  rest_api_id   = aws_api_gateway_rest_api.reviews_api.id
  stage_name    = "prod"
}