export type ParcelStatus =
	| 'PICKED_UP'
	| 'DEPOT_IN'
	| 'OUT_FOR_DELIVERY'
	| 'DELIVERY_FAILED'
	| 'DELIVERED'
	| 'RETURNED'

export interface ParcelListItem {
	parcelNumber: string
	customerNumber: string
	customer: string
	receiverName: string
	receiverCity: string
	codAmount: number
	pickupDate: string
	status: ParcelStatus | 'NO_EVENTS'
}

export interface Pagination {
	page: number
	limit: number
	total: number
	totalPages: number
}

export interface ParcelListResponse {
	data: ParcelListItem[]
	pagination: Pagination
}

export interface ParcelEvent {
	eventCode: ParcelStatus
	eventTime: string
	depot: string | null
	tour: string | null
	reasonCode: string | null
}

export interface ParcelDetail {
	parcelNumber: string
	customer: {
		customerNumber: string
		name: string
	}
	receiver: {
		name: string
		country: string
		zip: string
		city: string
	}
	codAmount: number
	pickupDate: string
	currentStatus: ParcelStatus | 'NO_EVENTS'
	events: ParcelEvent[]
}

export interface CustomerOption {
	id: number
	customerNumber: string
	name: string
}

export interface ParcelListFilters {
	parcelNumber: string
	customerId: string
	status: string
	dateFrom: string
	dateTo: string
	page: number
	limit: number
}
