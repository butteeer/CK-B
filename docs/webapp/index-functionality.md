# CK-B: home page

The home page lists the available exams and starts them.

| File | Purpose |
|---|---|
| `app/public/index.html` | Page structure and link preview tags |
| `app/public/css/theme.css` | Colours, fonts, buttons and navigation shared by all pages |
| `app/public/css/index.css` | Styles for this page only |
| `app/public/js/index.js` | Exam cards, search, filters and the start flow |
| `app/public/js/share.js` | `ckbShare()`: the device's share menu, or copy to clipboard |

## Exam list

Exams come from `GET /facilitator/api/v1/assements/` (the API's spelling). Search and the certification filters work in the browser. Exam text is always added with `textContent`, never as HTML.

`/?lab=<exam id>` opens the details of one exam. The Share button creates this link.

## Starting an exam

1. If a session already exists, the user continues it or ends it first.
2. `POST /facilitator/api/v1/exams/` creates the exam.
3. The page polls `GET /facilitator/api/v1/exams/:id/status` until the status is `READY`, then opens `/exam.html?id=<id>`.
4. On `PREPARATION_FAILED`, the user is asked to start again.

The bar at the top shows the current session, from `GET /facilitator/api/v1/exams/current`.

## Link previews

`app/services/route-service.js` replaces `{{origin}}` in `index.html` with the address of the site, because preview images need a full address. Previews only appear when the site is reachable from the internet.
