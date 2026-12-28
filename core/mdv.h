/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

#ifndef MDV_H
#define MDV_H

#include <stdint.h>

#ifdef __cplusplus
extern "C"
{
#endif

/*******************************************************************************
 ** Borrow the HTML for this callback only. A zero length permits a null address.
 ** Copy the bytes before returning zero for success. Never throw across the ABI.
 *******************************************************************************/
typedef int32_t (*MdvReceive)(void* context, const uint8_t* html, int32_t html_bytes);



/*******************************************************************************
 ** Version 1 borrows a non-null UTF-8 buffer of 0 to 48 MiB for one synchronous
 ** call. The receiver runs on the same thread. Context is opaque and may be null.
 ** Provide at least 512 KiB of stack. The limit is 16 Mi UTF-16 code units.
 ** The renderer shows authored HTML as literal text and formats Markdown.
 ** Independent calls share no state. Return 0 on success, 1 for version mismatch,
 ** 2 for bad arguments, 3 for decoding or rendering failure, 4 for receiver error.
 *******************************************************************************/
typedef int32_t (*MdvRender)(uint32_t version, const uint8_t* input, int32_t input_bytes, void* context, MdvReceive receive);



/*******************************************************************************
 ** This exported entry point implements the MdvRender contract above.
 *******************************************************************************/
int32_t mdv_render_v1(uint32_t version, const uint8_t* input, int32_t input_bytes, void* context, MdvReceive receive);

#ifdef __cplusplus
}
#endif

#endif
