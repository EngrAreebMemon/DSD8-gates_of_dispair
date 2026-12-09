# DSD-8 project deliverables

| Deliverable | Where | Notes |
| --- | --- | --- |
| Project report (Word) | [`report/DSD8_Processor_Project_Report_v4.docx`](report/DSD8_Processor_Project_Report_v4.docx) | Same content and numbers as the Markdown report. Update the table of contents in Word before exporting a PDF. |
| Plain-language guide | [`PROJECT_GUIDE.md`](PROJECT_GUIDE.md) · [`PROJECT_GUIDE.pdf`](PROJECT_GUIDE.pdf) | The whole project explained simply, with figures, a self-check quiz and a glossary. The PDF is made from the Markdown. |
| Project report (Markdown) | [`../README.md`](../README.md) | The repository README is the full report. |
| Website | [`website/dsd8-processor.html`](website/dsd8-processor.html) | Offline copy of the live page, <https://hamadbijarani.github.io/projects/sem-7/dsd8-processor.html>. Open it in a browser; it needs no other files. |
| GitHub repository | <https://github.com/iraslav/DSD8-gates_of_dispair> | RTL, testbenches, tests, tools and documentation. |
| Presentation (PPT) | _to be added_ | Place the team's slides in `presentation/`. |
| Video | _to be added_ | Add the link here after upload. |

## Headline results

- Speed-up against shift-and-add software: **22.7x** on the Iris MLP and **14.3x** on the MNIST CNN (40.0x and 21.8x against repeated-addition software).
- Verification: 18 / 18 unit testbenches, 24 / 24 conformance programs, 2,000 random programs and 486 network runs, all identical to the reference model. The gate-level netlist passes the same 18 unit tests and 24 programs.
- CPI 3.00 to 4.14 without slow I/O.
