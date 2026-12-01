// SPDX-License-Identifier: LicenseRef-Serra-Proprietary
// Copyright (c) 2026 The Serra Authors. All rights reserved.

import type { Metadata } from 'next';
import { DemoClient } from './DemoClient';

export const metadata: Metadata = { title: 'Serra Base Station · Venue demo' };

export default function DemoPage() {
  return <DemoClient />;
}
