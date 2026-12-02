# ssal-builder

A docker image to build [ssal project](https://github.com/craftingmod/ssal).

## Use

```sh
docker pull ghcr.io/craftingmod/ssal-builder:v0.1.0

docker tag \
    ghcr.io/craftingmod/ssal-builder:v0.1.0 \
    ssal-builder:ci
```

## Why

![Heavy build image](./docs/static/heavy.png)

Thankfully, AOSP build source doesn't need.