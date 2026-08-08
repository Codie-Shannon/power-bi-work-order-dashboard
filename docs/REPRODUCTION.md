# Reproduction

## Requirements

- Windows 10 or Windows 11
- Microsoft Power BI Desktop
- Git
- PowerShell 5.1 or later

## Open the report

1. Clone the repository.
2. Open `WorkOrderDashboard.pbix` in Power BI Desktop.
3. Confirm `sample_work_orders.csv` is the source data.
4. Refresh if Power BI requests a source-path update.
5. Review the KPI cards, charts, table, and Assigned To slicer.

## Repository verification

Run:

```powershell
.\tools\verify-repository.ps1
```

The verifier checks the PBIX package, CSV structure, approved evidence,
manual-review hash, privacy boundary, and required closure documents.

## Expected outcome

The report opens as a focused single-page operational dashboard using
synthetic work-order records.
