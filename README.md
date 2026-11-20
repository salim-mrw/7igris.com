<div class="offers-gallery">

    @forelse ($offers as $offer)

        <div class="offer-card">

            <div class="offer-card-image">
                <img
                    src="{{ asset('storage/' . $offer->img) }}"
                    alt="{{ $offer->name }}"
                    loading="lazy"
                >
            </div>

            <div class="offer-card-content">
                <div>
                    <div class="offer-card-title">
                        {{ $offer->name }}
                    </div>

                    <div class="offer-card-subtitle">
                        Offer #{{ $offer->id }}
                    </div>
                </div>

                <div class="offer-card-icon">
                    <x-heroicon-o-photo />
                </div>
            </div>

        </div>

    @empty
        <div class="offers-empty">
            No offers available
        </div>
    @endforelse

</div>

<style>
    .offers-gallery {
        display: flex;
        flex-wrap: nowrap;
        gap: 16px;
        width: 100%;
        overflow-x: auto;
        overflow-y: hidden;
        padding: 4px 2px 16px;
        scroll-snap-type: x mandatory;
        -webkit-overflow-scrolling: touch;
    }

    .offer-card {
        flex: 0 0 280px;
        min-width: 280px;
        overflow: hidden;
        border: 1px solid rgb(128 128 128 / 20%);
        border-radius: 12px;
        background: var(--fi-card-bg, white);
        scroll-snap-align: start;
        transition: border-color .2s, transform .2s;
    }

    .offer-card:hover {
        transform: translateY(-3px);
        border-color: #009999;
    }

    .offer-card-image {
        width: 100%;
        height: 155px;
        overflow: hidden;
        background: #f1f5f9;
    }

    .offer-card-image img {
        width: 100%;
        height: 100%;
        display: block;
        object-fit: cover;
    }

    .offer-card-content {
        display: flex;
        align-items: center;
        justify-content: space-between;
        gap: 12px;
        padding: 16px;
    }

    .offer-card-title {
        font-size: 14px;
        font-weight: 600;
        color: var(--fi-text, inherit);
    }

    .offer-card-subtitle {
        margin-top: 5px;
        font-size: 12px;
        color: #929292;
    }

    .offer-card-icon {
        width: 38px;
        height: 38px;
        flex: 0 0 38px;
        display: flex;
        align-items: center;
        justify-content: center;
        border-radius: 10px;
        color: #009999;
        background: rgb(0 153 153 / 10%);
    }

    .offer-card-icon svg {
        width: 21px;
        height: 21px;
    }

    .offers-empty {
        padding: 25px;
        color: #888;
    }

    .dark .offer-card {
        background: #18181b;
        border-color: #3f3f46;
    }
</style>