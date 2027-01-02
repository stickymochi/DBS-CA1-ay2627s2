\# HydroMax Shop: Reviews, Comments and Sales Dashboard



ST0525 Database Systems, CA1

Author: Chong Heng Jian (P2541655)



\## What I added

1\. \*\*Product reviews.\*\* A member can create, view, update and delete their own reviews.

2\. \*\*Comments and replies.\*\* Members can comment on reviews and reply to comments. Replies can be nested.

3\. \*\*Admin sales dashboard.\*\* An admin can filter, group, sort and export the sales orders to CSV.



The five original tables (member, member\_role, product, sale\_order, sale\_order\_item) are not changed.



\## Database

New tables: `review`, `review\_comment`.



All business rules are enforced inside PostgreSQL functions, not in the website code:



| Area | Functions |

|---|---|

| Reviews | create\_review, update\_review, delete\_review, get\_reviews, get\_product\_reviews |

| Comments | create\_comment, get\_comments, delete\_comment |

| Summary | get\_sale\_order\_summary, get\_sale\_order\_totals |



Rules enforced by the functions:

\- Only products from a COMPLETED order can be reviewed.

\- One review per member per product.

\- A member can only update or delete their own reviews.

\- The author of a review cannot add a top-level comment on their own review, but can reply to others.

\- A member can only delete their own comments (replies are deleted with them).

\- Deleting a review deletes its comments.



SQL files:

\- `ecommerce/review\_schema.sql`: review tables and review/comment functions

\- `ecommerce/dashboard\_schema.sql`: sales summary functions

\- `ecommerce/functions\_\&\_stored\_procedures.sql`: export of all functions from pgAdmin



\## How it works

Page -> route -> controller -> model -> database function.

The member id always comes from the login token, never from the request body.



\## How to run

1\. Create a PostgreSQL database called `ecommerce` and run the starter SQL (tables and `SeedData.sql`).

2\. Run `review\_schema.sql`, then `dashboard\_schema.sql`.

3\. In the `ecommerce` folder, create a `.env` file with DB\_HOST, DB\_USER, DB\_PASSWORD, DB\_NAME, DB\_PORT, JWT\_SECRET and PORT.

4\. Run `npm install`, then `npm run dev`.

5\. Open http://localhost:3000



\## Test logins

Password for all: `Password1!`

\- `admin` (admin role, can open the dashboard)

\- `johnsmith` (member)

\- `janetaylor` (member)

