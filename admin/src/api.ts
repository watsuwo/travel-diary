// 関数 adminConsole を呼ぶ。入力は { action, ... } (docs/consoles.md の「関数 adminConsole の中身」)。
import { httpsCallable, FunctionsError } from 'firebase/functions';
import { functions } from './firebase.ts';

const adminConsole = httpsCallable<Record<string, unknown>, unknown>(functions, 'adminConsole');

export async function call<T>(action: string, args: Record<string, unknown> = {}): Promise<T> {
  const result = await adminConsole({ action, ...args });
  return result.data as T;
}

/** 画面に出すエラーの文。関数の返す文 (日本語) か、つながらないときの文。 */
export function errorText(e: unknown): string {
  if (e instanceof FunctionsError) {
    if (e.code === 'functions/permission-denied') return '運営のアカウントではありません。';
    if (e.code === 'functions/resource-exhausted') return '操作の回数が多すぎます。しばらくしてからやり直してください。';
    if (e.code === 'functions/unavailable' || e.code === 'functions/internal') return 'つながりませんでした。時間をおいてやり直してください。';
    return `${e.message}。`;
  }
  return 'うまくいきませんでした。時間をおいてやり直してください。';
}
