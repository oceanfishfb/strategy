# Fraud Rule Strategy, Evaluated by Dollars, with SQL

## Summary
Compared fraud screening rules by net savings in dollars, not just by how many
frauds they catch. Rules were built on the training file (1.3M transactions) and
checked on a separate test file (556K transactions).

## Data
Sparkov simulated credit card transactions, from Kaggle:
[Simulated Credit Card Transactions](https://www.kaggle.com/kartik2112/fraud-detection)
## Folder Structure

```
card-fraud-sql-analysis/
    ├── README.md
    ├── fraudTrain.csv
    └── fraudTest.csv
    ├── queries.sql
```


The CSV files are not included because of their size. A free Kaggle account is
needed to download them. Tools: DuckDB, SQL.

## Assumptions
- Each flagged transaction costs $5 to review (changed to $15 in a sensitivity test).
- Fraud that is flagged counts as fully prevented.
- Net savings = fraud dollars caught minus review costs. Customer friction is not priced in.

## Key Findings
1. **Fraud dollars are concentrated in large amounts.** A cutoff of $200 flags about
   4.8% of transactions but covers 98.9% of fraud dollars in the training file.
2. **Best cutoff:** net savings peaked at $200 ($3.63M). Lower cutoffs flagged many
   more good transactions for little extra fraud caught. Cutoffs above $500 missed too much.
3. **Rule comparison on the test file at $5 per review:**
   over $200 in any category saved $991K, over $200 at night $912K,
   over $300 at night $884K, and over $500 online $705K.
4. **The best rule depends on review cost.** At $15 per review, "over $200 at night"
   ($842K) beat "over $200 in any category" ($738K), because it flags far fewer transactions.
5. **Results held on new data:** the ranking of rules on the test file matched the
   training file.

## Recommendation
With cheap reviews, use the broad $200 rule. With expensive reviews or a small team,
use the narrower night rule. Re-check the assumption of review cost before choosing.

## Limitations
The data is simulated, so real fraud and costs would differ. The cost model is simple
and ignores customer friction and fraud that slips through other controls.

## How to Run
1. Download the data from the Kaggle link and unzip it.
2. Put `fraudTrain.csv` and `fraudTest.csv` in the same folder as `queries.sql`.

3. Install [DuckDB](https://duckdb.org/install/), open a terminal in that folder,
   type `duckdb`, then run `.read queries.sql`.
4. The queries use DuckDB's `read_csv_auto` function. Other databases, such
as PostgreSQL, need a different command to load the CSV files.

## Files
- `queries.sql`: all queries
