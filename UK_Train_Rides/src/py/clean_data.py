import os
import pandas as pd


def main():
    df = pd.read_csv("data/raw/railway.csv")
    print("raw shape:", df.shape)

    # Standardize column names
    df.columns = [c.strip().lower().replace(" ", "_") for c in df.columns]

    # Clean categorical values and nulls
    df["ticket_class"] = df["ticket_class"].replace({"First Class": "First"})
    df["railcard"] = df["railcard"].fillna("No Railcard")
    df["reason_for_delay"] = df["reason_for_delay"].fillna("No Delay")
    df["reason_for_delay"] = df["reason_for_delay"].replace({
        "Signal failure": "Signal Failure",
        "Staff Shortage": "Staffing",
        "Weather Conditions": "Weather"
    })

    for col in ["departure_station", "arrival_destination"]:
        df[col] = df[col].replace({"Edinburgh": "Edinburgh Waverley"})

    # Parse dates and handle overnight trips
    df["date_of_purchase"] = pd.to_datetime(df["date_of_purchase"])
    df["date_of_journey"] = pd.to_datetime(df["date_of_journey"])

    def to_dt(time_col):
        return pd.to_datetime(
            df["date_of_journey"].dt.strftime("%Y-%m-%d") + " " + df[time_col],
            errors="coerce"
        )

    df["departure_dt"] = to_dt("departure_time")
    df["scheduled_arrival_dt"] = to_dt("arrival_time")
    df["actual_arrival_dt"] = to_dt("actual_arrival_time")

    m = df["scheduled_arrival_dt"] < df["departure_dt"]
    df.loc[m, "scheduled_arrival_dt"] += pd.Timedelta(days=1)

    m = df["actual_arrival_dt"] < df["departure_dt"]
    df.loc[m, "actual_arrival_dt"] += pd.Timedelta(days=1)

    # Derived features
    df["delay_minutes"] = ((df["actual_arrival_dt"] - df["scheduled_arrival_dt"]).dt.total_seconds() / 60).fillna(0).clip(lower=0)
    df["journey_hour"] = df["departure_dt"].dt.hour
    df["journey_month"] = df["date_of_journey"].dt.month_name()
    df["journey_day_name"] = df["date_of_journey"].dt.day_name()
    df["is_weekend"] = (df["date_of_journey"].dt.day_of_week >= 5).astype(int)
    df["route"] = df["departure_station"] + " -> " + df["arrival_destination"]
    df["days_before_travel"] = (df["date_of_journey"] - df["date_of_purchase"]).dt.days
    df["refund_flag"] = (df["refund_request"] == "Yes").astype(int)

    # Quick validation summary
    print("cleaned rows:", len(df))
    print("price range:", df["price"].min(), "-", df["price"].max())
    print("negative lead days:", (df["days_before_travel"] < 0).sum())
    print("journeys:", df["date_of_journey"].min().date(), "to", df["date_of_journey"].max().date())
    print(pd.crosstab(df["journey_status"], df["refund_request"]))

    os.makedirs("data/processed", exist_ok=True)
    df.to_csv("data/processed/railway_clean.csv", index=False)
    print("Saved data/processed/railway_clean.csv")


if __name__ == "__main__":
    main()