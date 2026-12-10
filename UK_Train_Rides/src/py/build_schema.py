import os
import pandas as pd


def main():
    df = pd.read_csv("data/processed/railway_clean.csv", parse_dates=["date_of_purchase", "date_of_journey"])
    out_dir = "data/processed"
    os.makedirs(out_dir, exist_ok=True)

    # 1. dim_date
    all_dates = pd.Series(pd.concat([df["date_of_purchase"], df["date_of_journey"]]).unique()).sort_values()
    dim_date = pd.DataFrame({
        "date_key": all_dates.dt.strftime("%Y%m%d").astype(int),
        "full_date": all_dates,
        "year": all_dates.dt.year,
        "month": all_dates.dt.month,
        "month_name": all_dates.dt.month_name(),
        "day": all_dates.dt.day,
        "day_of_week": all_dates.dt.day_of_week + 1,
        "day_name": all_dates.dt.day_name(),
        "is_weekend": (all_dates.dt.day_of_week >= 5).astype(int)
    })

    # 2. dim_station
    stations = sorted(set(df["departure_station"]).union(set(df["arrival_destination"])))
    dim_station = pd.DataFrame({
        "station_id": range(1, len(stations) + 1),
        "station_name": stations
    })
    station_map = dict(zip(dim_station["station_name"], dim_station["station_id"]))

    # 3. dim_ticket
    ticket_cols = ["purchase_type", "payment_method", "railcard", "ticket_class", "ticket_type"]
    dim_ticket = df[ticket_cols].drop_duplicates().reset_index(drop=True)
    dim_ticket.insert(0, "ticket_id", range(1, len(dim_ticket) + 1))

    # 4. dim_status
    status_cols = ["journey_status", "reason_for_delay", "refund_request"]
    dim_status = df[status_cols].drop_duplicates().reset_index(drop=True)
    dim_status.insert(0, "status_id", range(1, len(dim_status) + 1))

    # 5. fact_rides
    merged = df.merge(dim_ticket, on=ticket_cols, how="left").merge(dim_status, on=status_cols, how="left")
    fact_rides = pd.DataFrame({
        "transaction_id": merged["transaction_id"],
        "purchase_date_key": merged["date_of_purchase"].dt.strftime("%Y%m%d").astype(int),
        "journey_date_key": merged["date_of_journey"].dt.strftime("%Y%m%d").astype(int),
        "departure_station_id": merged["departure_station"].map(station_map),
        "arrival_station_id": merged["arrival_destination"].map(station_map),
        "ticket_id": merged["ticket_id"],
        "status_id": merged["status_id"],
        "time_of_purchase": merged["time_of_purchase"],
        "departure_time": merged["departure_time"],
        "arrival_time": merged["arrival_time"],
        "actual_arrival_time": merged["actual_arrival_time"],
        "journey_hour": merged["journey_hour"],
        "days_before_travel": merged["days_before_travel"],
        "price": merged["price"],
        "delay_minutes": merged["delay_minutes"],
        "is_delayed": (merged["journey_status"] == "Delayed").astype(int),
        "is_cancelled": (merged["journey_status"] == "Cancelled").astype(int),
        "refund_flag": merged["refund_flag"]
    })

    # Export tables
    tables = {
        "dim_date": dim_date,
        "dim_station": dim_station,
        "dim_ticket": dim_ticket,
        "dim_status": dim_status,
        "fact_rides": fact_rides
    }
    for name, table in tables.items():
        table.to_csv(os.path.join(out_dir, f"{name}.csv"), index=False)

    print(f"Exported star schema tables ({len(fact_rides):,} fact rows) to {out_dir}/")


if __name__ == "__main__":
    main()