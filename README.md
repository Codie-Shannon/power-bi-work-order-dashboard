# Power BI Work Order Dashboard

[![Validate Power BI Work Order Dashboard](https://github.com/Codie-Shannon/power-bi-work-order-dashboard/actions/workflows/validate-repository.yml/badge.svg)](https://github.com/Codie-Shannon/power-bi-work-order-dashboard/actions/workflows/validate-repository.yml)
[![Release](https://img.shields.io/github/v/release/Codie-Shannon/power-bi-work-order-dashboard)](https://github.com/Codie-Shannon/power-bi-work-order-dashboard/releases)

A focused Power BI dashboard using synthetic work-order data to demonstrate
operational KPI design, filtering, DAX-backed reporting, and management-ready
visualisation.

## What it shows

- total, open, completed, and overdue work-order KPIs;
- jobs by status and job type;
- open, in-progress, and overdue work;
- assigned-person filtering;
- operational reporting from a synthetic CSV source.

## Evidence

Screenshot Group 01 contains one approved full-dashboard image:

[`docs/screenshot-groups/screenshot-group-01-operational-reporting`](docs/screenshot-groups/screenshot-group-01-operational-reporting)

One image is intentional here: this is a focused single-page dashboard rather
than a multi-page application.

## Files

- `WorkOrderDashboard.pbix` - Power BI report
- `sample_work_orders.csv` - synthetic source data
- `dashboard-preview.png` - dashboard preview
- `docs/` - reproduction, release, and evidence documentation

## Reproduction

See [`docs/REPRODUCTION.md`](docs/REPRODUCTION.md).

## Status

Closed at **v1.0.0** and in maintenance mode.

The report package, source data, screenshot evidence, manual Power BI review,
repository verifier, GitHub Actions validation, release artifact, and checksum
are complete.

## Data boundary

All records are synthetic. No real company, client, employee, site, or work
order data is included.

Created and developed by **Codie Shannon**.
