# Rolling upgrade

Replace a running service with its next version while clients built against the
old one keep working. Three programs take part:

- `server_v1.hew` takes orders.
- `server_v2.hew` also takes gift notes, accepts back orders and can cancel.
- `shop.hew` was built against version 1. It places an order every 200 ms.

The servers publish the same name, `orders`, in a Hew cluster. The shop looks
the name up, so it needs no address change when version 2 takes over.

Run the whole upgrade from the repository root, with the Hew release named in
the [repository README](../../README.md):

```sh
make test-rolling-upgrade
```

```text
#9: accepted order-9 x1
#10: out of stock
...
#14: accepted order-14 x1
#15: an answer from a newer server; ask support
```

Order 10 is for a lamp, which version 1 does not have. Order 15 is for a lamp
too, but by then version 2 is running and answers `Backordered(14)`. The shop
has never heard of that answer, and handles it in the `_` arm that an open enum
requires.

## Change the contract safely

`orders_v1.hew` and `orders_v2.hew` hold the two versions of the contract. Check
the next version against the published one before you deploy it:

```sh
hew wire check apps/rolling_upgrade/orders_v2.hew --against apps/rolling_upgrade/orders_v1.hew
```

| Change in version 2 | Why an old shop still works |
| --- | --- |
| `gift_note: Option<string> @5 optional` | A missing optional field decodes as `.None`, and a version 1 server skips the field number it does not know. |
| `coupon ... deprecated` | The field keeps its number and still decodes. The check warns while code still uses it. |
| `Backordered(i64) @2` | `Answer` is `#[open]`, so old code already has an arm for unknown answers. |
| `cancel` | Old shops never call it. |

Try a change that is not safe, such as a new type for `quantity` or a new field
without `optional`. The check fails and names the field.

Both contracts carry `#[wire(owner = "orders.Orders")]`. It gives the interface
one identity in the cluster although the two versions live in different files.

## What the shop must handle

A server that shuts down withdraws its name first, so the next lookup finds
another server. A call that is already on its way can still fail. The shop then
looks the name up again and sends the same order again.

The first server may have accepted that order before the connection ended. In
this example nothing is lost, because the servers only answer. A service that
charges a card must remember order ids where every version can see them, and
answer a repeated id with the first result. The
[durable job service](../job_service/) shows how, with a database and an
idempotency key.

## Run it on your own machines

Every member of a cluster needs an enrolment signed by one authority key:

```sh
hew node authority --key authority.key
hew node admit --authority authority.key --key v1.key --output v1.enrollment
hew node admit --authority authority.key --key v2.key --output v2.enrollment
hew node admit --authority authority.key --key shop.key --output shop.enrollment
```

Start each program in the directory that holds its key and enrolment. A server
takes its listen address as an argument, such as `tcp://127.0.0.1:9101`, and the
shop the number of orders to place. The shop looks for servers on ports 9101
and 9102 of its own machine; change `seeds` in `shop.hew` for other addresses.
Keep `authority.key` off the machines that run the programs.
