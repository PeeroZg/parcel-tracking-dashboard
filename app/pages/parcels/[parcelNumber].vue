<script setup lang="ts">
import type { ParcelDetail } from '~~/types/parcel'

const route = useRoute()
const parcelNumber = route.params.parcelNumber as string

const { data: parcel, status: fetchStatus, error } = await useFetch<ParcelDetail>(
	`/api/parcels/${parcelNumber}`,
)

function statusColor(value: string) {
	switch (value) {
		case 'DELIVERED':
			return 'success'
		case 'DELIVERY_FAILED':
		case 'RETURNED':
			return 'error'
		case 'OUT_FOR_DELIVERY':
			return 'warning'
		default:
			return 'neutral'
	}
}

function formatDateTime(value: string) {
	const date = new Date(value)
	return date.toLocaleString('hr-HR', {
		day: '2-digit',
		month: '2-digit',
		year: 'numeric',
		hour: '2-digit',
		minute: '2-digit',
	})
}

const currency = new Intl.NumberFormat('hr-HR', { style: 'currency', currency: 'EUR' })
</script>

<template>
	<div class="mx-auto max-w-4xl space-y-6 p-6">
		<UButton
			label="Back to list"
			icon="i-lucide-arrow-left"
			variant="ghost"
			color="neutral"
			to="/"
		/>

		<UAlert
			v-if="error"
			color="error"
			variant="subtle"
			:title="error.statusCode === 404 ? 'Parcel not found' : 'Failed to load parcel'"
			:description="(error?.data as any)?.message || error?.message"
		/>

		<div v-else-if="fetchStatus === 'pending'" class="space-y-3">
	<USkeleton class="h-8 w-48" />
	<USkeleton class="h-32 w-full" />
	<USkeleton class="h-48 w-full" />
</div>

		<template v-else-if="parcel">
			<h1 class="font-mono text-2xl font-bold">
				{{ parcel.parcelNumber }}
			</h1>

			<div class="grid grid-cols-1 gap-4 rounded-lg border border-gray-200 p-5 dark:border-gray-800 sm:grid-cols-2">
				<div>
					<p class="text-sm text-gray-500">Customer</p>
					<p class="font-medium">{{ parcel.customer.name }}</p>
					<p class="text-xs text-gray-400">#{{ parcel.customer.customerNumber }}</p>
				</div>

				<div>
					<p class="text-sm text-gray-500">Receiver</p>
					<p class="font-medium">{{ parcel.receiver.name }}</p>
					<p class="text-xs text-gray-400">{{ parcel.receiver.zip }} {{ parcel.receiver.city }}, {{ parcel.receiver.country }}</p>
				</div>

				<div>
					<p class="text-sm text-gray-500">COD</p>
					<p class="font-medium">{{ currency.format(parcel.codAmount) }}</p>
				</div>

				<div>
					<p class="text-sm text-gray-500">Pickup date</p>
					<p class="font-medium">{{ parcel.pickupDate }}</p>
				</div>

				<div>
					<p class="text-sm text-gray-500">Current status</p>
					<UBadge :color="statusColor(parcel.currentStatus)" variant="subtle">
						{{ parcel.currentStatus }}
					</UBadge>
				</div>
			</div>

			<div>
				<h2 class="mb-3 text-lg font-semibold">
					Tracking history
				</h2>

				<ol v-if="parcel.events.length" class="space-y-3 border-l border-gray-200 pl-4 dark:border-gray-800">
					<li v-for="(evt, idx) in parcel.events" :key="idx" class="relative">
						<span class="absolute -left-[21px] top-1.5 size-2.5 rounded-full bg-gray-400" />
						<div class="flex flex-wrap items-center gap-2">
							<span class="text-sm text-gray-500">{{ formatDateTime(evt.eventTime) }}</span>
							<UBadge :color="statusColor(evt.eventCode)" variant="subtle">
								{{ evt.eventCode }}
							</UBadge>
							<span v-if="evt.depot" class="text-xs text-gray-400">Depot: {{ evt.depot }}</span>
							<span v-if="evt.tour" class="text-xs text-gray-400">Tour: {{ evt.tour }}</span>
							<span v-if="evt.reasonCode" class="text-xs text-gray-400">Reason: {{ evt.reasonCode }}</span>
						</div>
					</li>
				</ol>

				<p v-else class="text-gray-500">
					No tracking events recorded yet.
				</p>
			</div>
		</template>
	</div>
</template>
