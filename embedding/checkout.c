/* checkout.c - a C program that asks shipping.hew for prices. */
#include <inttypes.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>

/* These match the #[repr(C)] records in shipping.hew field for field. */
typedef struct {
  int64_t grams;
  int32_t length_mm;
  int32_t width_mm;
  int32_t height_mm;
  int32_t zone;
  bool express;
} Parcel;

typedef struct {
  int32_t status;
  int32_t days;
  int64_t cents;
} Price;

enum { SHIPPING_OK = 0, SHIPPING_TOO_LARGE = 1, SHIPPING_UNKNOWN_ZONE = 2 };

extern Price shipping_price(Parcel parcel);

static void quote(const char *item, Parcel parcel) {
  Price price = shipping_price(parcel);
  switch (price.status) {
  case SHIPPING_OK:
    printf("%-10s $%" PRId64 ".%02" PRId64 ", %" PRId32 " days\n", item,
           price.cents / 100, price.cents % 100, price.days);
    break;
  case SHIPPING_TOO_LARGE:
    printf("%-10s too large to ship\n", item);
    break;
  default:
    printf("%-10s no service to this zone\n", item);
    break;
  }
}

int main(void) {
  quote("book", (Parcel){450, 210, 140, 30, 1, false});
  quote("pillow", (Parcel){600, 600, 400, 200, 2, false});
  quote("medicine", (Parcel){120, 100, 60, 40, 3, true});
  quote("canoe", (Parcel){28000, 4900, 900, 400, 1, false});
  quote("postcard", (Parcel){10, 150, 100, 1, 7, false});
  return 0;
}
