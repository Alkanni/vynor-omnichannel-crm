## Summary

<!-- Perubahan produk dalam satu paragraf singkat. -->

## Related Issue

Refs #
<!-- Jangan pakai Closes/Fixes/Resolves: issue ditutup setelah post-merge verification (AGENTS.md §6). -->

## Changes Made

-

## Acceptance Criteria

- [ ]

## Verification

<!-- Pemeriksaan yang benar-benar dijalankan beserta hasilnya; tulis juga yang dilewati dan alasannya. -->

## Impact Assessment

<!-- Risiko LOW/MEDIUM/HIGH beserta alasannya. -->

## Documentation

- [ ] Reviewed affected system-map domains (`docs/architecture/README.md`) and ran `python3 scripts/architecture/atlas.py check`.
- [ ] Updated prose/diagrams when behavior or architecture changed (rendered and inspected changed diagrams), or stated here why the mapping is unchanged.
- [ ] Batch review PR only: regenerated inventory, recorded the review receipts, and `python3 scripts/architecture/atlas.py check --strict` passes. Other PRs leave receipts to the batch, and `generate` too unless they delete or rename monitored source (then they run `generate` and commit `generated/`).

## Risks/Limitations & Rollback

## Review Notes

<!-- Jalur cepat: mulai dengan "Fast lane: <criterion>" (Advisory, Docs, atau Tests; lihat AGENTS.md). Merge oleh pemilik sekaligus menjadi persetujuan Ready. -->
<!-- Migrasi lossy (menghapus atau mengubah data yang dibutuhkan image sebelumnya): tulis HIGH di baris pertama, dump yang wajib diambil sesaat sebelum upgrade, dan langkah rollback (down migration atau restore backup). Lihat AGENTS.md §3. -->
