# Review

## What failure means here

**Important:** the catalogue is only worth anything if every value is true and sourced. A wrong, invented or unsourced spec, an unknown value stored as `false` instead of `null`, or a device photo linked from an outside site is a failure.

- Behaviour claims need a file and line as evidence. Don't say "this breaks X" without pointing at the code.
- When you find a bug pattern, flag every place it occurs so all of them get fixed in one round.
- Specs are data. A new spec that changes Swift instead of adding a property to `Pomology/Data/properties.json` is a finding.
- Layout must adapt to window width, never to the kind of device. Anything that branches on iPhone, iPad or Mac is a finding. The app has no visionOS and no native Mac window tabs.
- Skip lockfiles, generated code, asset catalogue contents, and anything `scripts/check.sh` already checks.
- Style and naming are a Nit. Report five of those at most.
