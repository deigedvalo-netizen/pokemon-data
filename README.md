# Pokémon card price tracker

Collects daily market prices for about 20,000 Pokémon cards, stores them as a time series, and tests whether short-term price moves can be predicted.

I sell Pokémon cards on eBay and wanted real price history to make buying and selling decisions. The free API I use only returns today's prices, so I record them every day.

## What it does

- **Collects:** a scheduled GitHub Actions job pulls every card from the [Pokémon TCG API](https://pokemontcg.io), with TCGplayer (USD) and Cardmarket (EUR) prices.
- **Stores:** SQLite, with one row per card, date, source and printing. Running it twice in a day updates that day's rows instead of duplicating them.
- **Describes:** a separate table holds slow-changing facts such as species, rarity, set and popularity tier, joined on card ID.
- **Predicts:** estimates the 7-day price change for cards worth $50 or more, and labels each estimate with a confidence level.
- **Checks itself:** a walk-forward backtest scores every model using only data available at the time.

## Results so far

Data from June 26 to August 8, 2026: 44 days, 2.29 million price rows.

| Model | Average error (percentage points, lower is better) | Direction score |
| --- | --- | --- |
| Assume no change | **2.59** | **80.9%** |
| Blend (current) | 2.87 | 75.9% |
| Momentum | 3.34 | 74.7% |
| Pull back to 30-day average | 5.99 | 32.1% |

The current model does **not** beat assuming no change. An early two-day test suggested momentum had a small edge; 37 days of testing showed it didn't. The last model only scored cards where it had enough data, so its row covers fewer predictions.

## Problems solved

- **Collection stopped on August 8, 2026.** The compressed database reached GitHub's 100 MB file limit and every later save was rejected. The database now lives in a GitHub Release. Prices between August 9 and the fix can't be recovered.
- **A false 568% price jump.** The code was switching between price types from one day to the next. Each card now sticks to one type.
- **A damaged database.** An interrupted write cut the file short. The database now uses write-ahead logging and is checked before every save.

## Run it

```
pip install -r requirements.txt
python scraper.py --db pokemon_prices.db --max-pages 2
```

`--max-pages 2` is a quick test. Remove it to collect every card. A free `POKEMONTCG_API_KEY` raises the rate limit.

To run the backtest, download the newest `pokemon_prices-*.db.gz` from the `data` release, unzip it to `pokemon_prices.db`, then run:

```
python predict.py --db pokemon_prices.db --backtest
```

## Next

- Alert when a daily collection fails or when no prices change
- Try a model that uses volatility, set age and rarity, and release it only if it beats "no change"
