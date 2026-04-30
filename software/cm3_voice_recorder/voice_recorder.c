#include "CM3DS_MPS2.h"
#include "uart_stdout.h"
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#define I2S_BASE          0x40008000UL
#define ADPCM_BASE        0x40009000UL
#define SPI_BASE          0x4000A000UL
#define DMA_BASE          0x4000B000UL
#define BUTTON_BASE       0x4000C000UL
#define SDRAM_BUF_BASE    0x20010000UL

#define REG32(addr)       (*(volatile uint32_t *)(addr))

#define I2S_CTRL          REG32(I2S_BASE + 0x00)
#define I2S_DIV           REG32(I2S_BASE + 0x04)
#define I2S_STATUS        REG32(I2S_BASE + 0x08)
#define I2S_LAST_SAMPLE   REG32(I2S_BASE + 0x0c)
#define I2S_COUNT         REG32(I2S_BASE + 0x10)
#define I2S_IRQSTATUS     REG32(I2S_BASE + 0x14)

#define ADPCM_CTRL        REG32(ADPCM_BASE + 0x00)
#define ADPCM_STATUS      REG32(ADPCM_BASE + 0x00)
#define ADPCM_TOTALSAMPLES REG32(ADPCM_BASE + 0x04)
#define ADPCM_TOTALBLOCKS REG32(ADPCM_BASE + 0x08)
#define ADPCM_DATA        REG32(ADPCM_BASE + 0x0c)
#define ADPCM_RDBYTE      REG32(ADPCM_BASE + 0x10)

#define SPI_CTRL          REG32(SPI_BASE + 0x00)
#define SPI_DIV           REG32(SPI_BASE + 0x04)
#define SPI_STATUS        REG32(SPI_BASE + 0x08)
#define SPI_TXDATA        REG32(SPI_BASE + 0x0c)
#define SPI_RXDATA        REG32(SPI_BASE + 0x10)

#define DMA_CTRL          REG32(DMA_BASE + 0x00)
#define DMA_STATUS        REG32(DMA_BASE + 0x00)
#define DMA_BYTES         REG32(DMA_BASE + 0x04)
#define DMA_BLOCKS        REG32(DMA_BASE + 0x08)
#define DMA_CAPACITY      REG32(DMA_BASE + 0x0c)
#define DMA_ALIGN         REG32(DMA_BASE + 0x10)

#define BUTTON_STATUS     REG32(BUTTON_BASE + 0x00)
#define BUTTON_CLEAR      REG32(BUTTON_BASE + 0x04)
#define BUTTON_STOP_MASK  0x2U

#define SAMPLE_RATE       16000U
#define RECORD_SECONDS    600U
/* #define SIM_SHORT_RECORD  1 */
#ifdef SIM_SHORT_RECORD
#define TARGET_SAMPLES    505U
#else
#define TARGET_SAMPLES    (SAMPLE_RATE * RECORD_SECONDS)
#endif
#define I2S_PROBE_POLLS   200000U
#define FLASH_START_ADDR  0x000000U
#define WAV_HEADER_BYTES  60U
#define IMA_BLOCK_ALIGN   256U
#define IMA_SAMPLES_BLOCK (((IMA_BLOCK_ALIGN - 4U) * 2U) + 1U)
#define TARGET_BLOCKS     ((TARGET_SAMPLES + IMA_SAMPLES_BLOCK - 1U) / IMA_SAMPLES_BLOCK)
#define TARGET_DATA_BYTES (TARGET_BLOCKS * IMA_BLOCK_ALIGN)
#define CAPTURE_MEM_BYTES (8U * 1024U * 1024U)
#define FLASH_CAPACITY_BYTES (8U * 1024U * 1024U)
#define SPI_PAGE_SIZE     256U
#define SPI_SECTOR_SIZE   4096U
/* Keep all three disabled for clean WAV byte-stream export over UART. */
#define ENABLE_UART_LOG   0
#define ENABLE_SDRAM_DIAG 0
#define ENABLE_SDRAM_SELFTEST 0

static uint8_t block[IMA_BLOCK_ALIGN];

#if !ENABLE_SDRAM_DIAG
static void put_le16(uint8_t *p, uint16_t v)
{
  p[0] = (uint8_t)v;
  p[1] = (uint8_t)(v >> 8);
}

static void put_le32(uint8_t *p, uint32_t v)
{
  p[0] = (uint8_t)v;
  p[1] = (uint8_t)(v >> 8);
  p[2] = (uint8_t)(v >> 16);
  p[3] = (uint8_t)(v >> 24);
}
#endif

#if !ENABLE_SDRAM_DIAG
static void spi_cs(uint32_t deassert)
{
  SPI_CTRL = deassert ? 0x3U : 0x1U;
}

static uint8_t spi_xfer(uint8_t value)
{
  SPI_TXDATA = value;
  while (SPI_STATUS & 0x1U) {
  }
  return (uint8_t)SPI_RXDATA;
}

static void uart_putc_raw(uint8_t value)
{
  while (CM3DS_MPS2_UART0->STATE & 1U) {
  }
  CM3DS_MPS2_UART0->DATA = value;
}
#endif

static void copy_capture_block(uint8_t *dst, const volatile uint8_t *src)
{
  uint32_t i;
  for (i = 0; i < IMA_BLOCK_ALIGN; i++)
    dst[i] = src[i];
}

#if ENABLE_SDRAM_DIAG
static void print_block_bytes(const uint8_t *data, uint32_t count)
{
  uint32_t i;
  for (i = 0; i < count; i++)
    printf("%02x%s", data[i], (i + 1U == count) ? "" : " ");
}

static void dump_sdram_diagnostics(const volatile uint8_t *sdram_buf,
                                   uint32_t blocks_done,
                                   uint32_t dma_bytes)
{
  uint32_t block_idx;
  uint32_t byte_idx;
  uint32_t nonzero;
  uint32_t total_nonzero = 0;
  uint32_t zero_blocks = 0;
  uint32_t sum;
  uint32_t rolling = 2166136261UL;
  uint32_t max_blocks = dma_bytes / IMA_BLOCK_ALIGN;

  if (blocks_done > max_blocks)
    blocks_done = max_blocks;

  printf("SDRAM DIAG START blocks=%lu dma_bytes=%lu\r\n",
         (unsigned long)blocks_done, (unsigned long)dma_bytes);

  for (block_idx = 0; block_idx < blocks_done; block_idx++) {
    copy_capture_block(block, sdram_buf + (block_idx * IMA_BLOCK_ALIGN));
    nonzero = 0;
    sum = 0;
    for (byte_idx = 0; byte_idx < IMA_BLOCK_ALIGN; byte_idx++) {
      uint8_t v = block[byte_idx];
      if (v != 0U)
        nonzero++;
      sum += v;
      rolling ^= v;
      rolling *= 16777619UL;
    }
    total_nonzero += nonzero;
    if (nonzero == 0U)
      zero_blocks++;

    printf("B%03lu nz=%03lu sum=%05lu first=",
           (unsigned long)block_idx,
           (unsigned long)nonzero,
           (unsigned long)sum);
    print_block_bytes(block, 8U);
    printf(" last=");
    print_block_bytes(block + IMA_BLOCK_ALIGN - 8U, 8U);
    printf("\r\n");
  }

  printf("SDRAM DIAG SUMMARY blocks=%lu bytes=%lu total_nonzero=%lu zero_blocks=%lu hash=0x%08lx\r\n",
         (unsigned long)blocks_done,
         (unsigned long)(blocks_done * IMA_BLOCK_ALIGN),
         (unsigned long)total_nonzero,
         (unsigned long)zero_blocks,
         (unsigned long)rolling);
  printf("SDRAM DIAG END\r\n");
}
#endif

#if ENABLE_SDRAM_SELFTEST
static uint32_t sdram_selftest(void)
{
  volatile uint32_t *mem = (volatile uint32_t *)SDRAM_BUF_BASE;
  uint32_t i;
  uint32_t errors = 0;
  uint32_t got;
  uint32_t exp;
  const uint32_t words = 1024U;

  printf("SDRAM SELFTEST START words=%lu\r\n", (unsigned long)words);

  for (i = 0; i < words; i++)
    mem[i] = 0xa5000000UL ^ (i * 0x00010203UL);

  for (i = 0; i < words; i++) {
    exp = 0xa5000000UL ^ (i * 0x00010203UL);
    got = mem[i];
    if (got != exp) {
      if (errors < 16U)
        printf("SELFTEST MISMATCH A[%lu] got=0x%08lx exp=0x%08lx\r\n",
               (unsigned long)i, (unsigned long)got, (unsigned long)exp);
      errors++;
    }
  }

  for (i = 0; i < words; i++)
    mem[i] = 0x5a000000UL ^ (i * 0x01020304UL);

  for (i = 0; i < words; i++) {
    exp = 0x5a000000UL ^ (i * 0x01020304UL);
    got = mem[i];
    if (got != exp) {
      if (errors < 16U)
        printf("SELFTEST MISMATCH B[%lu] got=0x%08lx exp=0x%08lx\r\n",
               (unsigned long)i, (unsigned long)got, (unsigned long)exp);
      errors++;
    }
  }

  for (i = 0; i < words; i++)
    mem[i] = 0U;

  printf("SDRAM SELFTEST END errors=%lu\r\n", (unsigned long)errors);
  return errors;
}
#endif

#if !ENABLE_SDRAM_DIAG
static void flash_write_enable(void)
{
  spi_cs(0);
  spi_xfer(0x06);
  spi_cs(1);
}

static uint8_t flash_read_status(void)
{
  uint8_t sr;
  spi_cs(0);
  spi_xfer(0x05);
  sr = spi_xfer(0xff);
  spi_cs(1);
  return sr;
}

static void flash_wait_ready(void)
{
  while (flash_read_status() & 0x01U) {
  }
}

static void flash_sector_erase(uint32_t addr)
{
  flash_write_enable();
  spi_cs(0);
  spi_xfer(0x20);
  spi_xfer((uint8_t)(addr >> 16));
  spi_xfer((uint8_t)(addr >> 8));
  spi_xfer((uint8_t)addr);
  spi_cs(1);
  flash_wait_ready();
}

static void flash_page_program(uint32_t addr, const uint8_t *data, uint32_t len)
{
  uint32_t i;
  flash_write_enable();
  spi_cs(0);
  spi_xfer(0x02);
  spi_xfer((uint8_t)(addr >> 16));
  spi_xfer((uint8_t)(addr >> 8));
  spi_xfer((uint8_t)addr);
  for (i = 0; i < len; i++)
    spi_xfer(data[i]);
  spi_cs(1);
  flash_wait_ready();
}

static void flash_write(uint32_t addr, const uint8_t *data, uint32_t len)
{
  while (len) {
    uint32_t page_left = SPI_PAGE_SIZE - (addr & (SPI_PAGE_SIZE - 1U));
    uint32_t chunk = (len < page_left) ? len : page_left;
    flash_page_program(addr, data, chunk);
    addr += chunk;
    data += chunk;
    len -= chunk;
  }
}

static void flash_read(uint32_t addr, uint8_t *data, uint32_t len)
{
  uint32_t i;
  spi_cs(0);
  spi_xfer(0x03);
  spi_xfer((uint8_t)(addr >> 16));
  spi_xfer((uint8_t)(addr >> 8));
  spi_xfer((uint8_t)addr);
  for (i = 0; i < len; i++)
    data[i] = spi_xfer(0xff);
  spi_cs(1);
}

static void uart_send_flash_range(uint32_t addr, uint32_t len)
{
  uint32_t chunk;
  uint32_t i;

  while (len) {
    chunk = (len < IMA_BLOCK_ALIGN) ? len : IMA_BLOCK_ALIGN;
    flash_read(addr, block, chunk);
    for (i = 0; i < chunk; i++)
      uart_putc_raw(block[i]);
    addr += chunk;
    len -= chunk;
  }
}

static void flash_erase_range(uint32_t addr, uint32_t len)
{
  uint32_t end = addr + len;
  addr &= ~(SPI_SECTOR_SIZE - 1U);
  while (addr < end) {
    flash_sector_erase(addr);
    addr += SPI_SECTOR_SIZE;
  }
}
#endif

static void i2s_start(uint32_t channel)
{
  I2S_CTRL = 0x8U;
  I2S_DIV = 5U;       /* 12.5 MHz / (2 * (5 + 1)) = 1.04 MHz BCLK, about 16.28 kHz. */
  I2S_CTRL = 0x1U | ((channel & 1U) << 2); /* enable, selected channel, polling */
}

static void i2s_stop(void)
{
  I2S_CTRL = 0x0U;
}

static uint32_t i2s_probe_energy(uint32_t channel)
{
  uint32_t energy = 0;
  uint32_t i;
  int32_t sample;

  i2s_start(channel);
  for (i = 0; i < I2S_PROBE_POLLS; i++) {
    sample = (int32_t)I2S_LAST_SAMPLE;
    if (sample < 0)
      sample = -sample;
    if ((uint32_t)sample > energy)
      energy = (uint32_t)sample;
  }
  i2s_stop();
  return energy;
}

static void adpcm_init(void)
{
  ADPCM_CTRL = 0x18U;
  ADPCM_CTRL = 0x01U;
}

static void adpcm_flush(void)
{
  ADPCM_CTRL = 0x05U;
}

static void dma_init(void)
{
  DMA_CTRL = 0x7U; /* enable + clear pointers + clear overflow */
}

static void stop_button_clear(void)
{
  BUTTON_CLEAR = 1U;
}

static uint32_t stop_button_requested(void)
{
  return (BUTTON_STATUS & BUTTON_STOP_MASK) != 0U;
}

#if !ENABLE_SDRAM_DIAG
static void make_wav_header(uint8_t *hdr, uint32_t data_bytes, uint32_t samples)
{
  uint32_t byte_rate = SAMPLE_RATE * IMA_BLOCK_ALIGN / IMA_SAMPLES_BLOCK;
  memset(hdr, 0, WAV_HEADER_BYTES);
  memcpy(&hdr[0], "RIFF", 4);
  put_le32(&hdr[4], 52U + data_bytes);
  memcpy(&hdr[8], "WAVE", 4);
  memcpy(&hdr[12], "fmt ", 4);
  put_le32(&hdr[16], 20);
  put_le16(&hdr[20], 0x0011);
  put_le16(&hdr[22], 1);
  put_le32(&hdr[24], SAMPLE_RATE);
  put_le32(&hdr[28], byte_rate);
  put_le16(&hdr[32], IMA_BLOCK_ALIGN);
  put_le16(&hdr[34], 4);
  put_le16(&hdr[36], 2);
  put_le16(&hdr[38], IMA_SAMPLES_BLOCK);
  memcpy(&hdr[40], "fact", 4);
  put_le32(&hdr[44], 4);
  put_le32(&hdr[48], samples);
  memcpy(&hdr[52], "data", 4);
  put_le32(&hdr[56], data_bytes);
}
#endif

int main(void)
{
  uint32_t samples_done = 0;
  uint32_t blocks_done = 0;
  uint32_t expected_blocks = TARGET_BLOCKS;
#if !ENABLE_SDRAM_DIAG
  uint32_t data_addr = FLASH_START_ADDR + WAV_HEADER_BYTES;
  uint32_t data_bytes = 0;
  uint8_t header[WAV_HEADER_BYTES];
#endif
  uint32_t dma_bytes;
#if ENABLE_UART_LOG && !ENABLE_SDRAM_DIAG
  uint32_t i2s_overflow;
  uint32_t adpcm_overflow;
  uint32_t dma_overflow;
#endif
  const volatile uint8_t *sdram_buf = (const volatile uint8_t *)SDRAM_BUF_BASE;
#if !ENABLE_SDRAM_DIAG
  uint32_t i;
#endif
  uint32_t left_energy;
  uint32_t right_energy;
  uint32_t capture_channel;
  int stopped = 0;

  UartStdOutInit();
  stop_button_clear();
#if ENABLE_UART_LOG
  printf("CM3 voice recorder start\r\n");
#endif

#if ENABLE_SDRAM_SELFTEST
  sdram_selftest();
#endif

#if !ENABLE_SDRAM_DIAG
  SPI_DIV = 3U;
  spi_cs(1);
#endif
  if ((DMA_CAPACITY < TARGET_DATA_BYTES) ||
      (CAPTURE_MEM_BYTES < TARGET_DATA_BYTES) ||
      ((FLASH_CAPACITY_BYTES - WAV_HEADER_BYTES) < TARGET_DATA_BYTES)) {
#if ENABLE_UART_LOG
    printf("Capacity error target_bytes=%lu dma_capacity=%lu\r\n",
           (unsigned long)TARGET_DATA_BYTES,
           (unsigned long)DMA_CAPACITY);
#endif
    while (1) {
    }
  }

  left_energy = i2s_probe_energy(0);
  right_energy = i2s_probe_energy(1);
  capture_channel = (right_energy > left_energy) ? 1U : 0U;
#if ENABLE_UART_LOG
  printf("I2S probe left=%lu right=%lu select=%lu\r\n",
         (unsigned long)left_energy,
         (unsigned long)right_energy,
         (unsigned long)capture_channel);
#endif
  dma_init();
  adpcm_init();
  i2s_start(capture_channel);

  while (1) {
    if (!stopped &&
        ((I2S_COUNT >= TARGET_SAMPLES) ||
         (stop_button_requested() && (I2S_COUNT > 0U)))) {
      i2s_stop();
      samples_done = I2S_COUNT;
      expected_blocks = (samples_done + IMA_SAMPLES_BLOCK - 1U) / IMA_SAMPLES_BLOCK;
      adpcm_flush();
      stopped = 1;
    }

    blocks_done = DMA_BLOCKS;
    if (stopped && (blocks_done >= expected_blocks))
      break;
  }

  if (!stopped) {
    i2s_stop();
    samples_done = I2S_COUNT;
  }

  dma_bytes = DMA_BYTES;
#if ENABLE_SDRAM_DIAG
  {
    uint32_t i2s_overflow = I2S_IRQSTATUS & 0x1U;
    uint32_t adpcm_overflow = (ADPCM_STATUS >> 4) & 0x1U;
    uint32_t dma_overflow = (DMA_STATUS >> 2) & 0x1U;
    printf("Capture done samples=%lu i2s_count=%lu blocks=%lu expected_blocks=%lu dma_bytes=%lu\r\n",
           (unsigned long)samples_done,
           (unsigned long)I2S_COUNT,
           (unsigned long)blocks_done,
           (unsigned long)expected_blocks,
           (unsigned long)dma_bytes);
    printf("Overflow i2s/adpcm/dma=%lu/%lu/%lu\r\n",
           (unsigned long)i2s_overflow,
           (unsigned long)adpcm_overflow,
           (unsigned long)dma_overflow);
  }
  dump_sdram_diagnostics(sdram_buf, blocks_done, dma_bytes);
#else
  flash_erase_range(FLASH_START_ADDR, WAV_HEADER_BYTES + dma_bytes);
  make_wav_header(header, dma_bytes, samples_done);
  flash_write(FLASH_START_ADDR, header, WAV_HEADER_BYTES);
  for (i = 0; i < blocks_done; i++) {
    copy_capture_block(block, sdram_buf + (i * IMA_BLOCK_ALIGN));
    flash_write(data_addr, block, IMA_BLOCK_ALIGN);
    data_addr += IMA_BLOCK_ALIGN;
    data_bytes += IMA_BLOCK_ALIGN;
  }

#if ENABLE_UART_LOG
  i2s_overflow = I2S_IRQSTATUS & 0x1U;
  adpcm_overflow = (ADPCM_STATUS >> 4) & 0x1U;
  dma_overflow = (DMA_STATUS >> 2) & 0x1U;
  printf("WAV written to SPI flash: addr=0x%06x bytes=%lu samples=%lu i2s_count=%lu\r\n",
         FLASH_START_ADDR, (unsigned long)(WAV_HEADER_BYTES + data_bytes),
         (unsigned long)samples_done, (unsigned long)I2S_COUNT);
  printf("ADPCM blocks=%lu hw_samples=%lu dma_bytes=%lu overflow(i2s/adpcm/dma)=%lu/%lu/%lu\r\n",
         (unsigned long)blocks_done, (unsigned long)ADPCM_TOTALSAMPLES,
         (unsigned long)dma_bytes,
         (unsigned long)i2s_overflow, (unsigned long)adpcm_overflow,
         (unsigned long)dma_overflow);
  printf("** TEST PASSED **\r\n");
#endif

  /* Export the exact WAV file content stored in SPI flash. Disable UART_LOG first. */
#if !ENABLE_UART_LOG
  uart_send_flash_range(FLASH_START_ADDR, WAV_HEADER_BYTES + data_bytes);
#endif
#endif

  while (1) {
  }
}
