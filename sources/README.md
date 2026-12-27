# Packages in the image

`packages.tsv` was generated from the HyperOS 1.0 beta image with

```sh
dpkg-query -W --showformat='${source:Package}\t${source:Version}\t${binary:Package}\t${Version}\n'
```

See [THIRD_PARTY.md](../THIRD_PARTY.md) for how to get the source of a package.
