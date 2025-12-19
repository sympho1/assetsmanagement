module responses

import veb
import net.http
import src.http.dto

pub fn respond_ok[T](mut ctx veb.Context, data T) veb.Result {
	return ctx.json(dto.ApiResponse[T]{
		data: data
	})
}

pub fn respond_list[T](mut ctx veb.Context, data []T, page int, page_size int, total int) veb.Result {
	return ctx.json(dto.ApiResponseWithMeta[T]{
		data: data
		meta: dto.Meta{
			page: page
			page_size: page_size
			total: total
		}
	})
}

pub fn respond_error(mut ctx veb.Context, code string, message string, status http.Status, request_id string) veb.Result {
	ctx.res.set_status(status)
	return ctx.json(dto.ApiError{
		error: dto.ErrorDetails{
			code: code
			message: message
			request_id: request_id
		}
	})
}

pub fn respond_validation_error(mut ctx veb.Context, fields map[string]string, request_id string) veb.Result {
	ctx.res.set_status(.unprocessable_entity)
	return ctx.json(dto.ApiError{
		error: dto.ErrorDetails{
			code: 'VALIDATION_ERROR'
			message: 'Requête invalide'
			request_id: request_id
			details: fields
		}
	})
}