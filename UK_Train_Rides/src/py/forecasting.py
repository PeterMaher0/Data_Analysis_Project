import os
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
from sklearn.linear_model import Ridge
from sklearn.metrics import mean_absolute_error


def build_features(dates):
    df_feat = pd.DataFrame({"date": dates})
    df_feat["day_index"] = (df_feat["date"] - pd.Timestamp("2024-01-01")).dt.days
    df_feat["is_weekend"] = (df_feat["date"].dt.day_of_week >= 5).astype(int)
    dow_dummies = pd.get_dummies(df_feat["date"].dt.day_of_week, prefix="dow", dtype=int)
    return pd.concat([df_feat[["day_index", "is_weekend"]], dow_dummies], axis=1)


def main():
    df = pd.read_csv("data/processed/railway_clean.csv", parse_dates=["date_of_journey"])
    os.makedirs("data/forecasts", exist_ok=True)
    os.makedirs("outputs/figures", exist_ok=True)

    # Aggregate daily demand and revenue
    daily = df.groupby("date_of_journey").agg(
        rides=("transaction_id", "count"),
        revenue=("price", "sum")
    ).reset_index().rename(columns={"date_of_journey": "date"})

    X = build_features(daily["date"])

    # Backtest on last 14 days of April to measure error
    split = len(daily) - 14
    X_train, X_val = X.iloc[:split], X.iloc[split:]

    model_rev = Ridge(alpha=1.0).fit(X_train, daily["revenue"].iloc[:split])
    val_mae_rev = mean_absolute_error(daily["revenue"].iloc[split:], model_rev.predict(X_val))

    model_rides = Ridge(alpha=1.0).fit(X_train, daily["rides"].iloc[:split])
    val_mae_rides = mean_absolute_error(daily["rides"].iloc[split:], model_rides.predict(X_val))

    # Refit on full historical period and forecast May 2024
    model_rev.fit(X, daily["revenue"])
    model_rides.fit(X, daily["rides"])

    may_dates = pd.date_range("2024-05-01", "2024-05-31", freq="D")
    X_may = build_features(may_dates)

    forecast_df = pd.DataFrame({
        "date": may_dates,
        "day_name": may_dates.day_name(),
        "predicted_rides": np.round(model_rides.predict(X_may)).astype(int),
        "predicted_revenue_gbp": np.round(model_rev.predict(X_may), 2)
    })

    forecast_path = os.path.join("data", "forecasts", "may_2024_forecast.csv")
    forecast_df.to_csv(forecast_path, index=False)

    print(f"Validation MAE -> Revenue: GBP {val_mae_rev:,.2f}/day | Rides: {val_mae_rides:.1f}/day")
    print(f"May 2024 Forecast -> Total Rides: {forecast_df['predicted_rides'].sum():,} | Total Revenue: GBP {forecast_df['predicted_revenue_gbp'].sum():,.2f}")

    # Plot historical vs forecast daily revenue
    plt.rcParams["axes.spines.top"] = False
    plt.rcParams["axes.spines.right"] = False

    fig, ax = plt.subplots(figsize=(10, 4.5))
    ax.plot(daily["date"], daily["revenue"], color="#1f3a52", linewidth=1.3, label="Actual Daily Revenue")
    ax.plot(forecast_df["date"], forecast_df["predicted_revenue_gbp"], color="#d95f02", linestyle="--", linewidth=1.8, label="May 2024 Forecast")
    ax.axvline(pd.Timestamp("2024-05-01"), color="#7f8c8d", linestyle=":", linewidth=1.2)
    ax.set_ylabel("Daily Revenue (GBP)")
    ax.set_title("Daily Revenue Trend and May 2024 Forecast")
    ax.legend(frameon=False)
    plt.tight_layout()
    plt.savefig(os.path.join("outputs", "figures", "07_revenue_forecast.png"), dpi=300)
    plt.close()


if __name__ == "__main__":
    main()