<?php

namespace App\Filament\Widgets;

use App\Models\Offer;
use Filament\Widgets\Widget;

class OffersGallery extends Widget
{
    protected string $view = 'filament.widgets.offers-gallery';

    protected int | string | array $columnSpan = 'full';

    protected function getViewData(): array
    {
        return [
            'offers' => Offer::latest()->get(),
        ];
    }
}

<div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4">

    @foreach ($offers as $offer)
        <div class="bg-white dark:bg-gray-900 rounded-xl border border-gray-200 dark:border-gray-700 overflow-hidden shadow-sm">

            <img
                src="{{ asset('storage/' . $offer->img) }}"
                alt="{{ $offer->name }}"
                class="w-full aspect-video object-cover"
            >

            <div class="p-3">
                <h3 class="font-semibold text-gray-900 dark:text-white">
                    {{ $offer->name }}
                </h3>
            </div>

        </div>
    @endforeach

</div>