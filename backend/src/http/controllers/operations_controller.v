module controllers

import db.pg
import src.services
import src.http.dto

pub fn get_operations_list(mut db pg.DB, page int, page_size int) !([]dto.OperationResponse, int) {
	operations := services.get_all_operations(mut db, page, page_size) or {
		return error('Service error')
	}

	response := operations.map( dto.OperationResponse {

			id: it.id
			// ... autres champs

	})

	return response, operations.len
}

pub fn create_operation_from_request(mut db pg.DB, req dto.CreateOperationRequest) !dto.OperationResponse {
	operation := services.create_operation(mut db, req) or {
		return error('Failed to create operation')
	}

	return dto.OperationResponse{
		id: operation.id
		// ... autres champs
	}
}