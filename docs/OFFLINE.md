# Air-gapped installs

For clients whose box must never touch the internet.

## Build the bundle (on a machine with internet)

```bash
./scripts/offline-bundle.sh
```

This writes `pdib-bundle-YYYYMMDD.tar`, which contains every container image,
the models named in `.env`, the template files and a checksum list. Expect a
size of 15-30 GB, depending on the models.

## Load it on the client box

```bash
./scripts/offline-load.sh /media/usb/pdib-bundle-YYYYMMDD.tar
```

It verifies the checksums, loads the images and models, then runs the install
(first time) or the update (after that). Updating is the same steps with a
newer bundle.

## Check before handing over

- [ ] Upload a scanned PDF and a Word file, and confirm Docling extracts text
      from both. Some Docling builds download extra models the first time they
      read a document. Run this test while the box can still reach the
      internet, or build the bundle from a machine where the test has passed.
- [ ] Ask a question, and confirm the answer cites the uploaded file.
- [ ] `docker network inspect pdib_backend` shows `"Internal": true`.
- [ ] Unplug the network cable: chat and document search still work.
