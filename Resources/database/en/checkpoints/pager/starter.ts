// The pager: pages in memory, at most `capacity` of them unless the rest are dirty, and the
// free list of the file. Disk, Page, newFirstPage, Header and getU32/putU32 are ready.

class Pager {
  readonly disk: Disk;
  readonly capacity: number;

  constructor(disk: Disk, capacity: number) {
    this.disk = disk;
    this.capacity = capacity;
    // TODO: an empty disk gets page 1
  }

  get pageCount(): number {
    return 0; // TODO
  }

  // Page n, from memory if it is there, else from the disk.
  page(n: number): Page {
    return new Page(n, new Uint8Array(PAGE_SIZE)); // TODO
  }

  // The page changed: keep it in memory until flush().
  markDirty(page: Page): void {
    // TODO
  }

  isDirty(n: number): boolean {
    return false; // TODO
  }

  // The pages in memory, the least recently used first.
  cachedPages(): number[] {
    return []; // TODO
  }

  // Writes the dirty pages to the disk, in page order, after updating the file header.
  flush(): void {
    // TODO
  }

  // A blank page: from the free list if it has one, else a new page at the end of the file.
  allocate(): Page {
    return new Page(0, new Uint8Array(PAGE_SIZE)); // TODO
  }

  // Page n goes to the free list.
  free(n: number): void {
    // TODO
  }
}
