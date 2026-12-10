import os
import pandas as pd
import matplotlib.pyplot as plt


def main():
    df = pd.read_csv("data/processed/railway_clean.csv", parse_dates=["date_of_purchase", "date_of_journey"])
    fig_dir = os.path.join("outputs", "figures")
    os.makedirs(fig_dir, exist_ok=True)

    plt.rcParams["axes.spines.top"] = False
    plt.rcParams["axes.spines.right"] = False
    navy = "#1f3a52"
    accent = "#d95f02"
    gray = "#7f8c8d"

    # 1. Monthly Revenue and Ride Volume
    monthly = df.groupby(df["date_of_journey"].dt.to_period("M")).agg(
        rides=("transaction_id", "count"),
        revenue=("price", "sum")
    )
    monthly.index = monthly.index.astype(str)

    fig, ax1 = plt.subplots(figsize=(8, 4.5))
    ax1.bar(monthly.index, monthly["revenue"], color=navy, alpha=0.85, width=0.5, label="Revenue (GBP)")
    ax1.set_ylabel("Revenue (GBP)", color=navy)
    ax1.set_title("Monthly Revenue and Passenger Volume (Jan - Apr 2024)")

    ax2 = ax1.twinx()
    ax2.spines["top"].set_visible(False)
    ax2.plot(monthly.index, monthly["rides"], color=accent, marker="o", linewidth=2, label="Total Rides")
    ax2.set_ylabel("Number of Rides", color=accent)

    plt.tight_layout()
    plt.savefig(os.path.join(fig_dir, "01_monthly_trend.png"), dpi=300)
    plt.close()

    # 2. Top 10 Routes by Revenue
    top_routes = df.groupby("route")["price"].sum().sort_values(ascending=True).tail(10)
    fig, ax = plt.subplots(figsize=(9, 5))
    ax.barh(top_routes.index, top_routes.values, color=navy)
    ax.set_xlabel("Total Revenue (GBP)")
    ax.set_title("Top 10 Routes by Revenue")
    plt.tight_layout()
    plt.savefig(os.path.join(fig_dir, "02_top_routes_revenue.png"), dpi=300)
    plt.close()

    # 3. Hourly Departure Demand
    hourly = df.groupby("journey_hour")["transaction_id"].count()
    fig, ax = plt.subplots(figsize=(9, 4.5))
    ax.plot(hourly.index, hourly.values, color=navy, marker="o", linewidth=2)
    ax.axvspan(6, 9, color=accent, alpha=0.12, label="Morning Peak (6-9 AM)")
    ax.axvspan(16, 19, color=gray, alpha=0.15, label="Evening Peak (4-7 PM)")
    ax.set_xticks(range(0, 24))
    ax.set_xlabel("Departure Hour (24h)")
    ax.set_ylabel("Number of Rides")
    ax.set_title("Passenger Demand by Departure Hour")
    ax.legend(frameon=False)
    plt.tight_layout()
    plt.savefig(os.path.join(fig_dir, "03_hourly_demand.png"), dpi=300)
    plt.close()

    # 4. Delay and Cancellation Root Causes
    disrupted = df[df["journey_status"] != "On Time"]
    reasons = disrupted.groupby(["reason_for_delay", "journey_status"])["transaction_id"].count().unstack(fill_value=0)
    reasons = reasons.loc[reasons.sum(axis=1).sort_values(ascending=True).index]

    fig, ax = plt.subplots(figsize=(8.5, 4.5))
    reasons.plot(kind="barh", stacked=True, color=[accent, navy], ax=ax)
    ax.set_xlabel("Number of Affected Journeys")
    ax.set_ylabel("")
    ax.set_title("Disrupted Journeys by Cause and Status")
    ax.legend(title="", frameon=False)
    plt.tight_layout()
    plt.savefig(os.path.join(fig_dir, "04_delay_causes.png"), dpi=300)
    plt.close()

    # 5. Ticket Type vs Average Price and Volume
    ticket_summary = df.groupby("ticket_type").agg(
        rides=("transaction_id", "count"),
        avg_price=("price", "mean")
    ).sort_values("rides", ascending=False)

    fig, ax1 = plt.subplots(figsize=(7.5, 4.5))
    ax1.bar(ticket_summary.index, ticket_summary["rides"], color=navy, width=0.45)
    ax1.set_ylabel("Total Rides", color=navy)
    ax1.set_title("Ticket Types: Volume vs Average Price")

    ax2 = ax1.twinx()
    ax2.spines["top"].set_visible(False)
    ax2.plot(ticket_summary.index, ticket_summary["avg_price"], color=accent, marker="s", markersize=8, linewidth=2)
    ax2.set_ylabel("Average Price (GBP)", color=accent)

    plt.tight_layout()
    plt.savefig(os.path.join(fig_dir, "05_ticket_types.png"), dpi=300)
    plt.close()

    # 6. Refund Rate by Journey Status
    refund_rates = df.groupby("journey_status")["refund_flag"].mean() * 100
    fig, ax = plt.subplots(figsize=(6.5, 4))
    bars = ax.bar(refund_rates.index, refund_rates.values, color=[accent, navy, gray], width=0.45)
    ax.set_ylabel("Refund Request Rate (%)")
    ax.set_title("Refund Request Rate by Journey Status")
    for bar in bars:
        h = bar.get_height()
        ax.text(bar.get_x() + bar.get_width() / 2, h + 0.6, f"{h:.1f}%", ha="center", fontsize=9)
    plt.tight_layout()
    plt.savefig(os.path.join(fig_dir, "06_refund_rates.png"), dpi=300)
    plt.close()

    print(f"Saved 6 charts to {fig_dir}/")


if __name__ == "__main__":
    main()