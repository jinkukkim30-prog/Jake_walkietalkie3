import { NextResponse } from 'next/server';
import { getInviteByToken } from '../../../../lib/invites';

export async function GET(_: Request, { params }: { params: { token: string } }) {
  const token = params.token;
  const invite = await getInviteByToken(token);
  return NextResponse.json({ token, invite });
}
