/*
 *-----------------------------------------------------------------------------
 * The confidential and proprietary information contained in this file may
 * only be used by a person authorised under and to the extent permitted
 * by a subsisting licensing agreement from ARM Limited.
 *
 *            (C) COPYRIGHT 2010-2017  ARM Limited or its affiliates.
 *                ALL RIGHTS RESERVED
 *
 * This entire notice must be reproduced on all copies of this file
 * and copies of this file may only be made by a person if such person is
 * permitted to do so under the terms of a subsisting license agreement
 * from ARM Limited.
 *
 *      SVN Information
 *
 *      Checked In          : $Date: 2013-04-10 15:14:20 +0100 (Wed, 10 Apr 2013) $
 *
 *      Revision            : $Revision: 243501 $
 *
 *      Release Information : CM3DesignStart-r0p0-02rel0
 *-----------------------------------------------------------------------------
 */


#define FPGA_IMAGE

#if defined ( __CC_ARM   )
/******************************************************************************/
/* Retarget functions for ARM DS-5 Professional / Keil MDK                    */
/******************************************************************************/

#include <stdio.h>
#include <time.h>
#include <rt_misc.h>

#include "uart_stdout.h"

#pragma import(__use_no_semihosting_swi)

#ifdef FPGA_IMAGE

    // Headers only used by FPGA_IMAGE routines
    #include "CM3DS_MPS2.h"     // Defines RTC register
    #include <string.h>
    #include <rt_sys.h>

    /* Standard IO device handles. */
    #define STDIN   0x8001
    #define STDOUT  0x8002
    #define STDERR  0x8003

    /* Standard IO device name defines. */
    const char __stdin_name[]  = "STDIN";
    const char __stdout_name[] = "STDOUT";
    const char __stderr_name[] = "STDERR";
#endif

struct __FILE { int handle; /* Add whatever you need here */ };

// Verification tests only retarget stdio functions.
#ifndef FPGA_IMAGE
    FILE __stdout;
    FILE __stdin;
#endif


int fputc(int ch, FILE *f) {
  return (UartPutc(ch));
}

int fgetc(FILE *f) {
  return (UartPutc(UartGetc()));
}

int ferror(FILE *f) {
  /* Your implementation of ferror */
  return EOF;
}


void _ttywrch(int ch) {
  UartPutc (ch);
}

#ifdef FPGA_IMAGE
/*--------------------------- _sys_open --------------------------------------*/

FILEHANDLE _sys_open (const char *name, int openmode) {
   /* Register standard Input Output devices. */
   if (strcmp(name, "STDIN") == 0) {
      return (STDIN);
   }
   if (strcmp(name, "STDOUT") == 0) {
      return (STDOUT);
   }
   if (strcmp(name, "STDERR") == 0) {
      return (STDERR);
   }
   return (-1);
   //return (__sys_open (name, openmode));
}

/*--------------------------- _sys_close -------------------------------------*/

int _sys_close (FILEHANDLE fh) {
   if (fh > 0x8000) {
      return (0);
   }
   return (-1);
   //return (__sys_close (fh));
}

/*--------------------------- _sys_write -------------------------------------*/

int _sys_write (FILEHANDLE fh, const unsigned char  *buf, unsigned int len, int mode) {
   if (fh == STDOUT) {
      /* Standard Output device. */
      for (  ; len; len--) {
          UartPutc (*buf++);
      }
      return (0);
   }

   if (fh > 0x8000) {
      return (-1);
   }
   return (-1);
   //return (__sys_write (fh, buf, len));
}

/*--------------------------- _sys_read --------------------------------------*/

int _sys_read (FILEHANDLE fh, unsigned char *buf, unsigned int len, int mode) {
   if (fh == STDIN) {
      /* Standard Input device. */
      for (  ; len; len--) {
        *buf++ = UartGetc ();
      }
      return (0);
   }

   if (fh > 0x8000) {
      return (-1);
   }
   return (-1);
   //   return (__sys_read (fh, buf, len));
}

/*--------------------------- _sys_istty -------------------------------------*/

int _sys_istty (FILEHANDLE fh) {
   if (fh > 0x8000) {
      return (1);
   }
   return (0);
}

/*--------------------------- _sys_seek --------------------------------------*/

int _sys_seek (FILEHANDLE fh, long pos) {
   if (fh > 0x8000) {
      return (-1);
   }
   return (-1);
   //return (__sys_seek (fh, pos));
}

/*--------------------------- _sys_ensure ------------------------------------*/

int _sys_ensure (FILEHANDLE fh) {
   if (fh > 0x8000) {
      return (-1);
   }
   return (-1);
   //return (__sys_ensure (fh));
}

/*--------------------------- _sys_flen --------------------------------------*/

long _sys_flen (FILEHANDLE fh) {
   if (fh > 0x8000) {
      return (0);
   }
   return (-1);
   //return (__sys_flen (fh));
}

int _sys_tmpnam (char *name, int sig, unsigned maxlen) {
   return (1);
}

char *_sys_command_string (char *cmd, int len) {
   return (cmd);
}

int  system(const char * cmd)
{
   return (0);
}

time_t time(time_t * timer)
{
    time_t current;
    // Uses the simple up-counter in the FPGA control block, not the RTC
    current = CM3DS_MPS2_FPGASYS->COUNT1HZ;

    if (timer != NULL)
    {
        *timer = current;
    }

        return (current);
}

#endif

void _sys_exit(int return_code) {
label:  goto label;  /* endless loop */
}

#endif
