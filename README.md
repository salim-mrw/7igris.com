<div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-6">

    @forelse ($offers as $offer)

        <div class="group overflow-hidden rounded-2xl bg-white dark:bg-gray-900
                    border border-gray-200/80 dark:border-gray-700/70
                    shadow-sm hover:shadow-xl hover:-translate-y-1
                    transition-all duration-300">

            {{-- Image --}}
            <div class="relative overflow-hidden aspect-[16/10] bg-gray-100 dark:bg-gray-800">

                <img
                    src="{{ asset('storage/' . $offer->img) }}"
                    alt="{{ $offer->name }}"
                    loading="lazy"
                    class="w-full h-full object-cover
                           transition-transform duration-500
                           group-hover:scale-105"
                >

                {{-- Image overlay --}}
                <div class="absolute inset-0 bg-gradient-to-t
                            from-black/20 via-transparent to-transparent
                            opacity-0 group-hover:opacity-100
                            transition-opacity duration-300">
                </div>

            </div>

            {{-- Card Content --}}
            <div class="p-4">

                <div class="flex items-center justify-between gap-3">

                    <div class="min-w-0">
                        <h3 class="text-sm font-semibold text-gray-900
                                   dark:text-white truncate">
                            {{ $offer->name }}
                        </h3>

                        <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
                            Offer #{{ $offer->id }}
                        </p>
                    </div>

                    <div class="flex-shrink-0 w-9 h-9 rounded-xl
                                bg-primary-50 dark:bg-primary-400/10
                                flex items-center justify-center">

                        <svg xmlns="http://www.w3.org/2000/svg"
                             class="w-5 h-5 text-primary-600 dark:text-primary-400"
                             fill="none" viewBox="0 0 24 24"
                             stroke="currentColor" stroke-width="1.8">
                            <rect x="3" y="3" width="18" height="18" rx="3"/>
                            <circle cx="8.5" cy="8.5" r="1.5"/>
                            <path stroke-linecap="round" stroke-linejoin="round"
                                  d="m21 15-5-5L5 21"/>
                        </svg>

                    </div>

                </div>

            </div>

        </div>

    @empty

        <div class="col-span-full flex flex-col items-center justify-center
                    py-16 rounded-2xl border border-dashed
                    border-gray-300 dark:border-gray-700">

            <div class="w-14 h-14 rounded-2xl bg-gray-100
                        dark:bg-gray-800 flex items-center justify-center">

                <svg xmlns="http://www.w3.org/2000/svg"
                     class="w-7 h-7 text-gray-400"
                     fill="none" viewBox="0 0 24 24"
                     stroke="currentColor" stroke-width="1.5">
                    <rect x="3" y="3" width="18" height="18" rx="2"/>
                    <circle cx="8.5" cy="8.5" r="1.5"/>
                    <path stroke-linecap="round" stroke-linejoin="round"
                          d="m21 15-5-5L5 21"/>
                </svg>

            </div>

            <p class="mt-4 text-sm font-semibold text-gray-700 dark:text-gray-300">
                No offers available
            </p>

            <p class="mt-1 text-xs text-gray-500">
                Slider images will appear here.
            </p>

        </div>

    @endforelse

</div>