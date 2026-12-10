import type { QueueEvent } from '../types.ts';
import { EventList, Loading, useCall } from '../ui.tsx';

export function QueuePage() {
  const loaded = useCall<QueueEvent[]>('reviewQueue');
  return (
    <>
      <h1>確認待ち {loaded.data && <span className="count">{loaded.data.length}件</span>}</h1>
      <p className="sub">公式ページで会期と休館日を確かめてから公開してください。公開したイベントだけがアプリのイベントの一覧に出ます。</p>
      <Loading loaded={loaded}>
        {(events) => {
          const weekend = events.filter((e) => e.isThisWeekend);
          const later = events.filter((e) => !e.isThisWeekend);
          return (
            <>
              <section>
                <h2>次の週末に開くもの <span className="count">{weekend.length}件</span></h2>
                {weekend.length ? <EventList events={weekend} fromQueue /> : <p className="empty">次の週末に開くイベントが確認待ちになると、ここに出ます。</p>}
              </section>
              <section>
                <h2>それ以外 <span className="count">{later.length}件</span></h2>
                {later.length ? <EventList events={later} fromQueue /> : <p className="empty">それ以外のイベントが確認待ちになると、ここに出ます。</p>}
              </section>
            </>
          );
        }}
      </Loading>
    </>
  );
}
