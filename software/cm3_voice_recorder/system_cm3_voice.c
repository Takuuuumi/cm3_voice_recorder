#include "CM3DS_MPS2.h"

#define VOICE_SYSTEM_CLOCK (12500000UL)

uint32_t SystemCoreClock = VOICE_SYSTEM_CLOCK;

void SystemCoreClockUpdate(void)
{
  SystemCoreClock = VOICE_SYSTEM_CLOCK;
}

void SystemInit(void)
{
#ifdef UNALIGNED_SUPPORT_DISABLE
  SCB->CCR |= SCB_CCR_UNALIGN_TRP_Msk;
#endif
  SystemCoreClock = VOICE_SYSTEM_CLOCK;
}
