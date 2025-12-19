module dto

pub struct ApiResponse[T] {
pub:
	data T
}

pub struct ApiResponseWithMeta[T] {
pub:
    data []T
    meta Meta
}

pub struct Meta {
pub:
	page      int
	page_size int
	total     int
}

pub struct ApiError {
pub:
	error ErrorDetails
}

pub struct ErrorDetails {
pub:
	code       string                 @[json: code]
	message    string                 @[json: message]
	request_id string                 @[json: request_id]
	details    ?map[string]string     @[json: details]
}
