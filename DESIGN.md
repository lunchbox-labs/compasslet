# Compasslet design

Compasslet follows the Lunchbox Labs [design foundation](https://github.com/lunchbox-labs/.github/blob/main/brand/foundation.md)
and [organisation colours](https://github.com/lunchbox-labs/.github/blob/main/brand/colors.md).
Read the [iOS guide](https://github.com/lunchbox-labs/.github/blob/main/brand/ios.md) before
changing the app and the [web guide](https://github.com/lunchbox-labs/.github/blob/main/brand/web.md)
before changing the docs site in `website/`. Those guides own the tokens, contrast, type,
spacing, shape and motion; this file records only Compasslet's own constraints.

- Keep iOS semantic colours, such as the system backgrounds, `label`, `secondaryLabel` and
  `separator`, in both appearances. The web's tinted neutrals don't replace them.
- The rounded bold display voice is for the main reading and onboarding or permission titles.
  Navigation titles, settings and body text keep SF Pro. Changing readings use monospaced digits
  and keep the person's readout size choices.
- The dial's red north marker is functional, not a brand accent. It is distinguished by shape as
  well as colour, and direction stays readable without colour.
- Under Reduce Motion, show steady text or a dial with reduced movement. New transitions follow
  the foundation's timing and no-bounce rule.
- The Live Activity, CarPlay and the Dynamic Island are system-hosted. Leave CarPlay templates'
  layout to CarPlay, resolve custom dial colours with the car's traits, keep travel direction
  distinct from the phone's magnetic heading, and when visible text is shortened, keep the full
  reading and its freshness in what VoiceOver speaks.
